/**
 * Prompt suggestions, like Claude Code: after the agent settles, a cheap model guesses
 * your next prompt and shows it as ghost text in the empty editor.
 * Tab or Right arrow fills it in for editing, Enter sends it, Esc or typing dismisses it.
 * /suggest on|off toggles it. Uses Claude Haiku through the claude-code (subscription) provider.
 */
import { CustomEditor, type ExtensionAPI, type ExtensionContext } from "@earendil-works/pi-coding-agent";
import { matchesKey, renderFakeCursor, truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";

const PROVIDER = "claude-code";
const MODEL_ID = "claude-haiku-5-5";
const CURSOR = renderFakeCursor(" "); // what the editor draws at the end of a line

const SYSTEM_PROMPT = `You are not the assistant in this conversation. You are an autocomplete for the USER's keyboard.
You get a transcript between a user and their coding agent. Output the exact text the USER would type next into the prompt box.

The test: the user reads it and thinks "I was just about to type that."

Rules:
- 1 to 12 words, one line, written in the user's voice and style (look at their earlier messages: casing, terseness, typos are fine).
- If the agent asked a question or offered options, give the user's answer: "yes", "go with option 2", "use postgres".
- If the agent finished a task, give the obvious next command: "run the tests", "commit this", "push it".
- Never write as the agent. Never start with "I'll", "Let me", "Here's", "I can", "I've".
- Never explain, summarize, praise, or thank ("looks good", "thanks", "great work").
- Never ask the agent a question unless the user clearly would. No new ideas the user never hinted at.
- No quotes, no prefix like "User:", no punctuation flourishes.

If you are not confident, output exactly NONE.`;

// Things only the agent would say; drop them if the model slips into assistant voice.
const AGENT_VOICE = /^(i'll|i will|i've|i have|i can|i'm|let me|let's|here's|here is|great|got it|thanks|thank you|looks good)/i;

export function cleanSuggestion(raw: string): string | undefined {
	const line = raw.trim().split("\n")[0]?.trim().replace(/^["'`]+|["'`]+$/g, "").trim() ?? "";
	if (!line || /^none\.?$/i.test(line) || AGENT_VOICE.test(line) || line.split(/\s+/).length > 15) return undefined;
	return line.slice(0, 200);
}

/** Draw the suggestion after the fake cursor on the first line that has one. */
export function addGhost(lines: string[], width: number, ghost: string, dim: (s: string) => string): string[] {
	const i = lines.findIndex((l) => l.includes(CURSOR));
	if (i < 0) return lines;
	const line = lines[i]!;
	const prefix = line.slice(0, line.indexOf(CURSOR) + CURSOR.length);
	const room = width - visibleWidth(prefix) - 1;
	if (room < 4) return lines;
	const text = truncateToWidth(ghost, room, "…");
	const out = [...lines];
	out[i] = prefix + dim(text) + " ".repeat(Math.max(0, width - visibleWidth(prefix) - visibleWidth(text)));
	return out;
}

class SuggestEditor extends CustomEditor {
	suggestion: string | undefined;
	onDismiss?: () => void;
	dim: (s: string) => string = (s) => s;

	clearSuggestion(): void {
		this.suggestion = undefined;
		this.onDismiss?.();
	}

	handleInput(data: string): void {
		if (this.suggestion && this.getText() === "") {
			const s = this.suggestion;
			if (matchesKey(data, "tab") || matchesKey(data, "right")) {
				this.clearSuggestion();
				this.setText(s);
				return;
			}
			if (matchesKey(data, "enter")) {
				this.clearSuggestion();
				this.setText(s);
				super.handleInput(data);
				return;
			}
			if (matchesKey(data, "escape")) {
				this.clearSuggestion();
				return;
			}
		}
		// Any other key (including typing) cancels a pending request and hides the ghost.
		this.clearSuggestion();
		super.handleInput(data);
	}

	render(width: number): string[] {
		const lines = super.render(width);
		if (!this.suggestion || this.getText() !== "") return lines;
		return addGhost(lines, width, this.suggestion, this.dim);
	}
}

function recentTranscript(ctx: ExtensionContext): string {
	const parts: string[] = [];
	for (const entry of ctx.sessionManager.getBranch().slice().reverse()) {
		if (entry.type !== "message") continue;
		const msg = entry.message as { role?: string; content?: unknown };
		if (msg.role !== "user" && msg.role !== "assistant") continue;
		const content = typeof msg.content === "string" ? [{ type: "text", text: msg.content }] : (msg.content as any[]) ?? [];
		const text = content.filter((c) => c?.type === "text").map((c) => c.text).join("\n").trim();
		if (!text) continue;
		const clipped = text.length > 3000 ? `…${text.slice(-3000)}` : text;
		parts.unshift(`${msg.role.toUpperCase()}:\n${clipped}`);
		if (parts.length >= 6) break;
	}
	return parts.join("\n\n");
}

export default function (pi: ExtensionAPI) {
	let enabled = true;
	let editor: SuggestEditor | undefined;
	let requestRender: (() => void) | undefined;
	let pending: AbortController | undefined;
	let warned = false;

	const cancel = () => {
		pending?.abort();
		pending = undefined;
	};

	pi.on("session_start", (_e, ctx) => {
		if (ctx.mode !== "tui") return;
		ctx.ui.setEditorComponent((tui, theme, keybindings) => {
			editor = new SuggestEditor(tui, theme, keybindings);
			editor.dim = (s) => ctx.ui.theme.fg("dim", s);
			editor.onDismiss = cancel;
			requestRender = () => tui.requestRender();
			return editor;
		});
	});

	pi.on("agent_start", () => {
		cancel();
		if (editor) editor.suggestion = undefined;
	});

	pi.on("session_shutdown", cancel);

	pi.on("agent_settled", async (event, ctx) => {
		if (!enabled || event.aborted || !editor || ctx.mode !== "tui") return;
		const model = ctx.modelRegistry.find(PROVIDER, MODEL_ID);
		if (!model) {
			if (!warned) ctx.ui.notify(`prompt-suggest: ${PROVIDER}/${MODEL_ID} not available`, "warning");
			warned = true;
			return;
		}
		const transcript = recentTranscript(ctx);
		if (!transcript) return;

		cancel();
		const controller = new AbortController();
		pending = controller;
		try {
			const res = await ctx.modelRegistry.complete(
				model,
				{
					systemPrompt: SYSTEM_PROMPT,
					messages: [
						{
							role: "user",
							content: [
								{
									type: "text",
									text: `<transcript>\n${transcript}\n</transcript>\n\nWhat does the USER type next? Output only their message, or NONE.`,
								},
							],
							timestamp: Date.now(),
						},
					],
				},
				{ signal: controller.signal },
			);
			if (controller.signal.aborted || res.stopReason !== "stop") return;
			const text = res.content.filter((c): c is { type: "text"; text: string } => c.type === "text").map((c) => c.text).join("");
			const suggestion = cleanSuggestion(text);
			// Only show if the user hasn't started typing meanwhile.
			if (suggestion && editor.getText() === "" && ctx.isIdle()) {
				editor.suggestion = suggestion;
				requestRender?.();
			}
		} catch {
			// Suggestions are best-effort; never surface errors.
		} finally {
			if (pending === controller) pending = undefined;
		}
	});

	pi.registerCommand("suggest", {
		description: "Toggle next-prompt suggestions: /suggest on|off",
		handler: async (args, ctx) => {
			const arg = args.trim().toLowerCase();
			enabled = arg === "on" ? true : arg === "off" ? false : !enabled;
			if (!enabled) {
				cancel();
				editor?.clearSuggestion();
				requestRender?.();
			}
			ctx.ui.notify(`Prompt suggestions ${enabled ? "on" : "off"}`, "info");
		},
	});
}
