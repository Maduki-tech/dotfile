/**
 * Names the chat after its first reply so the Herdr agents list says what it's about.
 * A cheap model writes a 2-6 word topic; it becomes the session name (/resume) and the
 * terminal title Herdr shows. A name set by hand (/name) is never replaced.
 * /retitle asks again from the latest messages.
 */
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

const PROVIDER = "claude-code";
const MODEL_ID = "claude-haiku-5-5";

const SYSTEM_PROMPT = `You name chat sessions between a user and a coding agent.
Output a 2 to 6 word title for what the chat is about, like "Herdr agent tab titles" or "Fix login redirect loop".
Sentence case, no quotes, no trailing punctuation, nothing else.`;

export function cleanTitle(raw: string): string | undefined {
	const line = raw.trim().split("\n")[0]?.trim().replace(/^["'`*#\s]+|["'`*.\s]+$/g, "") ?? "";
	if (!line || line.length > 60) return undefined;
	return line;
}

function transcript(ctx: ExtensionContext): string {
	const parts: string[] = [];
	for (const entry of ctx.sessionManager.getBranch()) {
		if (entry.type !== "message") continue;
		const msg = entry.message as { role?: string; content?: unknown };
		if (msg.role !== "user" && msg.role !== "assistant") continue;
		const content = typeof msg.content === "string" ? [{ type: "text", text: msg.content }] : ((msg.content as any[]) ?? []);
		const text = content.filter((c) => c?.type === "text").map((c) => c.text).join("\n").trim();
		if (text) parts.push(`${msg.role.toUpperCase()}:\n${text.slice(0, 1500)}`);
	}
	// The opening shows the intent; the tail shows where it went.
	const picked = parts.length > 6 ? [...parts.slice(0, 2), ...parts.slice(-4)] : parts;
	return picked.join("\n\n");
}

export default function (pi: ExtensionAPI) {
	let busy = false;

	const show = (ctx: ExtensionContext, name: string | undefined) => {
		if (name && ctx.hasUI) ctx.ui.setTitle(name);
	};

	const name = async (ctx: ExtensionContext, force: boolean) => {
		const current = pi.getSessionName();
		if (busy || (current && !force)) return;
		const model = ctx.modelRegistry.find(PROVIDER, MODEL_ID);
		const text = transcript(ctx);
		if (!model || !text) return;
		busy = true;
		try {
			const res = await ctx.modelRegistry.complete(model, {
				systemPrompt: SYSTEM_PROMPT,
				messages: [{ role: "user", content: [{ type: "text", text: `<chat>\n${text}\n</chat>\n\nTitle:` }], timestamp: Date.now() }],
			});
			const title = cleanTitle(res.content.filter((c): c is { type: "text"; text: string } => c.type === "text").map((c) => c.text).join(""));
			if (!title) return;
			pi.setSessionName(title);
			show(ctx, title);
		} catch {
			// Best-effort: an untitled chat is fine.
		} finally {
			busy = false;
		}
	};

	pi.on("session_start", (_e, ctx) => show(ctx, pi.getSessionName()));
	pi.on("session_info_changed", (e, ctx) => show(ctx, e.name));
	pi.on("agent_settled", (e, ctx) => {
		if (!e.aborted) void name(ctx, false);
	});

	pi.registerCommand("retitle", {
		description: "Rename this chat from what it's about now",
		handler: async (_args, ctx) => {
			await name(ctx, true);
			ctx.ui.notify(`Chat: ${pi.getSessionName() ?? "(no title)"}`, "info");
		},
	});
}
