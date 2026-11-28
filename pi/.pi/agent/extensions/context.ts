import type { ExtensionAPI, ExtensionCommandContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth } from "@earendil-works/pi-tui";

type Usage = {
	tokens: number | null;
	percent: number | null;
	contextWindow: number;
};

type Category = { name: string; tokens: number; color: string };

const TOKEN_CHARS = 4;
const AUTOCOMPACT_PERCENT = 15;

function estimate(value: unknown): number {
	if (value === undefined || value === null) return 0;
	try {
		return Math.ceil(JSON.stringify(value).length / TOKEN_CHARS);
	} catch {
		return 0;
	}
}

function formatTokens(value: number | null): string {
	if (value === null) return "?";
	if (value < 1000) return value.toLocaleString("en-US");
	return `${(value / 1000).toFixed(value >= 10000 ? 0 : 1)}K`;
}

function formatPercent(value: number | null): string {
	return value === null ? "?" : `${value.toFixed(1)}%`;
}

function bar(value: number, total: number, width: number, fill: string, empty: string): string {
	if (total <= 0) return empty.repeat(width);
	const filled = Math.max(0, Math.min(width, Math.round((value / total) * width)));
	return fill.repeat(filled) + empty.repeat(width - filled);
}

class ContextView {
	private theme: any;
	private cached?: { width: number; lines: string[] };

	constructor(theme: any, private ctx: ExtensionCommandContext) {
		this.theme = theme;
	}

	invalidate(): void {
		this.cached = undefined;
	}

	render(width: number): string[] {
		if (this.cached?.width === width) return this.cached.lines;

		const usage = this.ctx.getContextUsage() as Usage | null;
		const model = this.ctx.model;
		const contextWindow = usage?.contextWindow ?? model?.contextWindow ?? 0;
		const used = usage?.tokens ?? null;
		const percent = usage?.percent ?? (used !== null && contextWindow ? (used / contextWindow) * 100 : null);
		const options = this.ctx.getSystemPromptOptions() as any;
		const prompt = this.ctx.getSystemPrompt();
		const contextEntries = this.ctx.sessionManager.buildContextEntries() as any[];

		// Pi exposes the total and prompt inputs, but not a public per-category
		// counter. These are the same categories shown by the built-in view,
		// calculated from the current prompt inputs with a conservative estimate.
		const promptTokens = estimate(prompt);
		const toolsTokens = estimate(options.activeTools ?? options.tools ?? options.toolSnippets);
		const contextTokens = estimate(options.contextFiles);
		const skillsTokens = estimate(options.skills);
		const messageTokens = contextEntries.reduce((sum, entry) =>
			sum + (entry?.type === "message" ? estimate(entry.message) : 0), 0);

		const categories: Category[] = [
			{ name: "System prompt", tokens: promptTokens, color: "accent" },
			{ name: "System tools", tokens: toolsTokens, color: "warning" },
			{ name: "System context", tokens: contextTokens, color: "muted" },
			{ name: "Skills", tokens: skillsTokens, color: "success" },
			{ name: "Messages", tokens: messageTokens, color: "text" },
		];
		const estimatedTotal = categories.reduce((sum, category) => sum + category.tokens, 0);
		// The public API exposes the exact total but not exact category counters.
		// Scale our category estimates to that total so the breakdown reconciles.
		if (used !== null && estimatedTotal > 0) {
			const scale = used / estimatedTotal;
			for (const category of categories) category.tokens = Math.round(category.tokens * scale);
		}
		const total = used ?? categories.reduce((sum, category) => sum + category.tokens, 0);
		const free = contextWindow ? Math.max(0, contextWindow - total - (contextWindow * AUTOCOMPACT_PERCENT) / 100) : null;
		const compact = contextWindow ? (contextWindow * AUTOCOMPACT_PERCENT) / 100 : null;

		const paint = (color: any, text: string) => this.theme.fg(color, text);
		const title = paint("accent", "Context Usage");
		const modelLabel = model ? ((model as any).name ?? `${model.provider}/${model.id}`) : "No model";
		const multiplier = (model as any)?.usageMultiplier ?? (model as any)?.costMultiplier;
		const modelSuffix = multiplier ? ` (${multiplier}x usage)` : ` (${model?.contextWindow ? formatTokens(model.contextWindow) : "?"} context)`;
		const modelLine = `${paint("accent", modelLabel)} ${paint("dim", modelSuffix)}`;
		const usageLine = `${paint("text", `${formatTokens(total)}/${formatTokens(contextWindow)} tokens`)} ${paint("dim", `(${formatPercent(percent)})`)}`;
		const lines: string[] = ["", ` ${title}`, ` ${modelLine}`, ` ${usageLine}`, "", ` ${paint("muted", "Estimated usage by category")}`];

		for (const category of categories) {
			const pct = contextWindow ? (category.tokens / contextWindow) * 100 : 0;
			const swatch = paint(category.color, "▣");
			lines.push(` ${swatch} ${category.name.padEnd(16)} ${paint(category.color, formatTokens(category.tokens).padStart(7))} ${paint("dim", `tokens (${pct.toFixed(1)}%)`)}`);
		}
		lines.push(` ${paint("muted", "▣")} ${"Free space".padEnd(16)} ${paint("success", formatTokens(free).padStart(7))} ${paint("dim", `tokens (${contextWindow ? ((free! / contextWindow) * 100).toFixed(1) : "?"}%)`)}`);
		lines.push(` ${paint("warning", "▣")} ${"Autocompact buffer".padEnd(16)} ${paint("warning", formatTokens(compact).padStart(7))} ${paint("dim", `tokens (${AUTOCOMPACT_PERCENT}.0%)`)}`);

		// Add a compact visual meter, while keeping every line terminal-safe.
		const meterWidth = Math.max(10, Math.min(42, width - 4));
		lines.splice(1, 0, ` ${paint("accent", bar(total, contextWindow, meterWidth, "▰", "▱"))}`);
		this.cached = { width, lines: lines.map((line) => truncateToWidth(line, width)) };
		return this.cached.lines;
	}
}

export default function (pi: ExtensionAPI) {
	let visible = false;

	pi.registerCommand("context", {
		description: "Toggle the context usage widget",
		handler: async (_args, ctx) => {
			if (ctx.mode !== "tui") {
				const usage = ctx.getContextUsage();
				ctx.ui.notify(`Context: ${formatTokens(usage?.tokens ?? null)}/${formatTokens(usage?.contextWindow ?? ctx.model?.contextWindow ?? 0)} tokens`, "info");
				return;
			}

			visible = !visible;
			if (!visible) {
				ctx.ui.setWidget("context-usage", undefined);
				return;
			}

			ctx.ui.setWidget("context-usage", (_tui, theme) => new ContextView(theme, ctx));
		},
	});

	pi.on("session_shutdown", (_event, ctx) => {
		visible = false;
		ctx.ui.setWidget("context-usage", undefined);
	});
}
