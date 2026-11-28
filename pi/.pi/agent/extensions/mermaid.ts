/**
 * Renders ```mermaid blocks from finished assistant messages as inline images.
 * Uses mmdc (@mermaid-js/mermaid-cli). PNGs are cached by content hash in ~/.cache/pi-mermaid.
 * Images are custom entries: shown in the TUI, never sent to the LLM.
 */
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Box, Image, Text } from "@earendil-works/pi-tui";

interface MermaidEntry {
	file?: string;
	source: string;
	error?: string;
}

const CACHE = join(homedir(), ".cache", "pi-mermaid");
const BLOCK = /```mermaid[^\n]*\n([\s\S]*?)```/g;

export function extractMermaid(text: string): string[] {
	return [...text.matchAll(BLOCK)].map((m) => m[1].trim()).filter(Boolean);
}

export default function (pi: ExtensionAPI) {
	pi.registerEntryRenderer<MermaidEntry>("mermaid", (entry, _opts, theme) => {
		const data = entry.data;
		const box = new Box(1, 0);
		if (data?.file && existsSync(data.file)) {
			const png = readFileSync(data.file).toString("base64");
			box.addChild(new Image(png, "image/png", { fallbackColor: (s) => theme.fg("dim", s) }, { maxWidthCells: 100, maxHeightCells: 40 }));
		} else {
			const why = data?.error ?? "rendered image missing from cache";
			box.addChild(new Text(theme.fg("warning", `mermaid: ${why}`), 0, 0));
			// The transcript hides the block, so show the source here instead.
			if (data?.source) box.addChild(new Text(theme.fg("dim", data.source), 0, 0));
		}
		return box;
	});

	// Hide finished blocks so the built-in ASCII renderer does not draw them; the image entry follows the turn.
	pi.registerMarkdownTransformer(
		(md, { isStreaming }) => (isStreaming ? md : md.replace(BLOCK, "_◆ mermaid diagram (image below)_")),
		{ messageTypes: ["assistant"] },
	);

	// Collect in message_end, append in turn_end: entries appended mid-message are not drawn live.
	let pending: string[] = [];
	pi.on("message_end", (event, ctx) => {
		const msg = event.message;
		if (msg.role !== "assistant" || ctx.mode !== "tui") return;
		const text = (msg.content as Array<{ type: string; text?: string }>)
			.filter((c) => c.type === "text")
			.map((c) => c.text ?? "")
			.join("\n");
		pending.push(...extractMermaid(text));
	});

	pi.on("turn_end", async (_event, ctx) => {
		const blocks = pending;
		pending = [];
		if (!blocks.length) return;

		mkdirSync(CACHE, { recursive: true });
		const dark = ctx.ui.theme.appearance !== "light";
		for (const source of blocks) {
			const hash = createHash("sha1").update(`${dark}\n${source}`).digest("hex").slice(0, 16);
			const input = join(CACHE, `${hash}.mmd`);
			const file = join(CACHE, `${hash}.png`);
			if (!existsSync(file)) {
				writeFileSync(input, source);
				const r = await pi.exec(
					"mmdc",
					["-q", "-i", input, "-o", file, "-t", dark ? "dark" : "default", "-b", "transparent", "-s", "2"],
					{ timeout: 30_000 },
				);
				if (r.code !== 0 || !existsSync(file)) {
					const error = (r.stderr || r.stdout).trim().split("\n").slice(0, 4).join("\n") || `mmdc exited ${r.code}`;
					pi.appendEntry<MermaidEntry>("mermaid", { source, error });
					continue;
				}
			}
			pi.appendEntry<MermaidEntry>("mermaid", { file, source });
		}
	});
}
