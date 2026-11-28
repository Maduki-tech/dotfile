/**
 * Compact Tools Extension
 *
 * At the end of each agent run, collapses all tool calls from that run into a
 * compact toggle card showing:
 * - A clickable toggle header with the tool call count and breakdown
 * - The list of files changed in that run (max 5 displayed while collapsed)
 *
 * Clicking the toggle card, pressing Alt+T, or running /compact-tools toggles
 * the native tool call cards back open or closed.
 */

import { homedir } from "node:os";
import { isAbsolute, relative } from "node:path";
import type {
	AgentToolResult,
	ExtensionAPI,
	ExtensionContext,
	Theme,
	ToolRenderResultOptions,
	ToolRenderers,
} from "@earendil-works/pi-coding-agent";
import { Box, type Component, Container, MouseRegion, Text } from "@earendil-works/pi-tui";

type RenderContext = Parameters<NonNullable<ToolRenderers["renderCall"]>>[2];

const ENTRY_TYPE = "compact-tools-summary";
const MAX_DISPLAYED_FILES = 5;
const FALLBACK_PREVIEW_LINES = 10;

interface ToolCallRecord {
	id: string;
	toolName: string;
	isError: boolean;
}

interface ChangedFileRecord {
	path: string;
	action: "edit" | "write";
}

interface CompactToolsEntryData {
	runId: string;
	toolCallIds: string[];
	toolCalls: ToolCallRecord[];
	filesChanged: ChangedFileRecord[];
}

interface ActiveRun {
	id: string;
	toolCallIds: string[];
	toolCallsById: Map<string, ToolCallRecord>;
	toolArgsById: Map<string, Record<string, unknown>>;
	filesChangedByPath: Map<string, ChangedFileRecord>;
}

interface WrapperRenderState {
	wrapperBox?: Box;
	innerCallComponent?: Component;
	innerResultComponent?: Component;
}

function formatDisplayPath(rawPath: string, cwd: string): string {
	const trimmed = rawPath.trim();
	if (!trimmed) return trimmed;

	if (isAbsolute(trimmed)) {
		const rel = relative(cwd, trimmed);
		if (rel && !rel.startsWith("..") && !isAbsolute(rel)) {
			return rel;
		}
		const home = homedir();
		if (trimmed.startsWith(`${home}/`) || trimmed === home) {
			return `~${trimmed.slice(home.length)}`;
		}
		return trimmed;
	}

	return trimmed.replace(/^\.\//, "");
}

function extractPathFromArgs(args: Record<string, unknown> | undefined): string | undefined {
	if (!args) return undefined;
	const candidate = args.path ?? args.filePath ?? args.file_path;
	return typeof candidate === "string" && candidate.trim().length > 0 ? candidate : undefined;
}

function getFileChangeAction(toolName: string): "edit" | "write" | undefined {
	if (toolName === "edit") return "edit";
	if (toolName === "write") return "write";
	return undefined;
}

function formatToolBreakdown(toolCalls: ToolCallRecord[]): string {
	const counts = new Map<string, number>();
	for (const call of toolCalls) {
		counts.set(call.toolName, (counts.get(call.toolName) ?? 0) + 1);
	}
	return [...counts.entries()]
		.sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
		.map(([name, count]) => (count > 1 ? `${name} x${count}` : name))
		.join(", ");
}

function truncateInline(text: string, maxLen: number): string {
	const singleLine = text.replace(/\s+/g, " ").trim();
	if (singleLine.length <= maxLen) return singleLine;
	return `${singleLine.slice(0, maxLen - 3)}...`;
}

function createFallbackCallComponent(toolName: string, args: unknown, theme: Theme): Component {
	let label = theme.fg("toolTitle", theme.bold(toolName));
	if (args && typeof args === "object") {
		const preview = truncateInline(JSON.stringify(args), 80);
		if (preview && preview !== "{}") {
			label += ` ${theme.fg("dim", preview)}`;
		}
	}
	return new Text(label, 0, 0);
}

function createFallbackResultComponent(
	result: AgentToolResult<unknown>,
	options: ToolRenderResultOptions,
	theme: Theme,
	context: RenderContext,
): Component {
	const textParts = result.content
		.filter((block): block is { type: "text"; text: string } => block.type === "text" && block.text.length > 0)
		.map((block) => block.text);
	const output = textParts.join("\n");
	if (!output) return new Container();

	const lines = output.split("\n");
	const displayLines = options.expanded ? lines : lines.slice(0, FALLBACK_PREVIEW_LINES);
	const remaining = lines.length - displayLines.length;

	let rendered = displayLines.map((line) => theme.fg("toolOutput", line)).join("\n");
	if (remaining > 0) {
		rendered +=
			theme.fg("muted", `\n... (${remaining} more lines, `) +
			context.keyHint("app.tools.expand", "to expand") +
			theme.fg("muted", ")");
	}
	return new Text(rendered, 0, 0);
}

class ToggleSummaryCard implements Component {
	private readonly data: CompactToolsEntryData;
	private readonly theme: Theme;
	private readonly isExpanded: () => boolean;
	private readonly onToggle: () => void;
	private box: Box;
	private region: MouseRegion;
	private lastExpandedState: boolean | undefined;

	constructor(data: CompactToolsEntryData, theme: Theme, isExpanded: () => boolean, onToggle: () => void) {
		this.data = data;
		this.theme = theme;
		this.isExpanded = isExpanded;
		this.onToggle = onToggle;
		this.box = new Box(1, 0, (text) => this.theme.bg("customMessageBg", text));
		this.region = new MouseRegion(this.box, (event) => {
			if (event.type !== "click" || event.button !== "left") {
				return undefined;
			}
			this.onToggle();
			this.rebuild();
			return { handled: true };
		});
		this.rebuild();
	}

	private rebuild(): void {
		const expanded = this.isExpanded();
		this.lastExpandedState = expanded;
		this.box.clear();

		const totalCalls = this.data.toolCalls.length;
		const errorCount = this.data.toolCalls.filter((c) => c.isError).length;
		const breakdown = formatToolBreakdown(this.data.toolCalls);
		const arrow = expanded ? "▾" : "▸";
		const countLabel = totalCalls === 1 ? "1 tool call" : `${totalCalls} tool calls`;

		let header = `${this.theme.fg("accent", arrow)} ${this.theme.bold(countLabel)}`;
		if (breakdown) {
			header += this.theme.fg("muted", ` (${breakdown})`);
		}
		if (errorCount > 0) {
			const errLabel = errorCount === 1 ? "1 error" : `${errorCount} errors`;
			header += ` ${this.theme.fg("error", `[${errLabel}]`)}`;
		}
		header += this.theme.fg("dim", expanded ? "  click or Alt+T to compact" : "  click or Alt+T to expand");

		const lines: string[] = [header];

		const files = this.data.filesChanged;
		if (files.length > 0) {
			lines.push(this.theme.fg("muted", `Files changed (${files.length}):`));
			const visibleFiles = expanded ? files : files.slice(0, MAX_DISPLAYED_FILES);
			for (const file of visibleFiles) {
				const badge =
					file.action === "write" ? this.theme.fg("success", "+") : this.theme.fg("warning", "~");
				lines.push(`  ${badge} ${this.theme.fg("accent", file.path)}`);
			}
			if (!expanded && files.length > MAX_DISPLAYED_FILES) {
				const hiddenCount = files.length - MAX_DISPLAYED_FILES;
				lines.push(this.theme.fg("dim", `  ... +${hiddenCount} more`));
			}
		}

		this.box.addChild(new Text(lines.join("\n"), 0, 0));
	}

	invalidate(): void {
		this.rebuild();
		this.box.invalidate();
	}

	render(width: number): string[] {
		if (this.lastExpandedState !== this.isExpanded()) {
			this.rebuild();
		}
		return [...this.region.render(width)];
	}

	handleMouse(event: Parameters<MouseRegion["handleMouse"]>[0]): ReturnType<MouseRegion["handleMouse"]> {
		return this.region.handleMouse(event);
	}
}

export default function (pi: ExtensionAPI) {
	let autoCompactEnabled = true;
	let runCounter = 0;
	let currentRun: ActiveRun | null = null;
	let latestRunId: string | undefined;

	const compactedRuns = new Set<string>();
	const expandedRuns = new Set<string>();
	const toolCallToRunId = new Map<string, string>();
	const runToolCallIds = new Map<string, string[]>();
	const toolInvalidators = new Map<string, () => void>();
	const cardComponentsByRun = new Map<string, Set<ToggleSummaryCard>>();

	function isToolHidden(toolCallId: string): boolean {
		const runId = toolCallToRunId.get(toolCallId);
		if (!runId) return false;
		return compactedRuns.has(runId) && !expandedRuns.has(runId);
	}

	function invalidateRun(runId: string): void {
		const cards = cardComponentsByRun.get(runId);
		if (cards) {
			for (const card of cards) {
				card.invalidate();
			}
		}
		const toolCallIds = runToolCallIds.get(runId) ?? [];
		for (const toolCallId of toolCallIds) {
			toolInvalidators.get(toolCallId)?.();
		}
	}

	function toggleRun(runId: string): boolean {
		if (expandedRuns.has(runId)) {
			expandedRuns.delete(runId);
		} else {
			expandedRuns.add(runId);
		}
		invalidateRun(runId);
		return expandedRuns.has(runId);
	}

	function startRunIfNeeded(): ActiveRun {
		if (!currentRun) {
			runCounter += 1;
			currentRun = {
				id: `run-${Date.now()}-${runCounter}`,
				toolCallIds: [],
				toolCallsById: new Map(),
				toolArgsById: new Map(),
				filesChangedByPath: new Map(),
			};
		}
		return currentRun;
	}

	function reconstructFromSession(ctx: ExtensionContext): void {
		currentRun = null;
		latestRunId = undefined;
		compactedRuns.clear();
		expandedRuns.clear();
		toolCallToRunId.clear();
		runToolCallIds.clear();
		toolInvalidators.clear();
		cardComponentsByRun.clear();

		for (const entry of ctx.sessionManager.getBranch()) {
			if (entry.type !== "custom" || entry.customType !== ENTRY_TYPE) {
				continue;
			}
			const data = entry.data as CompactToolsEntryData | undefined;
			if (!data || !data.runId || !Array.isArray(data.toolCallIds)) {
				continue;
			}
			compactedRuns.add(data.runId);
			runToolCallIds.set(data.runId, data.toolCallIds);
			for (const toolCallId of data.toolCallIds) {
				toolCallToRunId.set(toolCallId, data.runId);
			}
			latestRunId = data.runId;
		}
	}

	pi.on("session_start", async (_event, ctx) => {
		reconstructFromSession(ctx);
	});

	pi.on("session_tree", async (_event, ctx) => {
		reconstructFromSession(ctx);
	});

	pi.on("agent_start", async () => {
		startRunIfNeeded();
	});

	pi.on("tool_execution_start", async (event) => {
		const run = startRunIfNeeded();
		if (!run.toolCallsById.has(event.toolCallId)) {
			run.toolCallIds.push(event.toolCallId);
			run.toolCallsById.set(event.toolCallId, {
				id: event.toolCallId,
				toolName: event.toolName,
				isError: false,
			});
		}
		if (event.args && typeof event.args === "object") {
			run.toolArgsById.set(event.toolCallId, event.args as Record<string, unknown>);
		}
		toolCallToRunId.set(event.toolCallId, run.id);
	});

	pi.on("tool_execution_end", async (event, ctx) => {
		const run = currentRun;
		if (!run) return;

		const record = run.toolCallsById.get(event.toolCallId);
		if (record) {
			record.isError = event.isError;
		}

		if (!event.isError) {
			const action = getFileChangeAction(event.toolName);
			if (action) {
				const rawPath = extractPathFromArgs(run.toolArgsById.get(event.toolCallId));
				if (rawPath) {
					const displayPath = formatDisplayPath(rawPath, ctx.cwd);
					const existing = run.filesChangedByPath.get(displayPath);
					if (!existing) {
						run.filesChangedByPath.set(displayPath, { path: displayPath, action });
					}
				}
			}
		}
	});

	pi.on("agent_settled", async () => {
		const run = currentRun;
		currentRun = null;

		if (!autoCompactEnabled || !run || run.toolCallIds.length === 0) {
			return;
		}

		const data: CompactToolsEntryData = {
			runId: run.id,
			toolCallIds: [...run.toolCallIds],
			toolCalls: run.toolCallIds
				.map((id) => run.toolCallsById.get(id))
				.filter((record): record is ToolCallRecord => record !== undefined),
			filesChanged: [...run.filesChangedByPath.values()],
		};

		compactedRuns.add(run.id);
		runToolCallIds.set(run.id, data.toolCallIds);
		latestRunId = run.id;

		for (const toolCallId of data.toolCallIds) {
			toolCallToRunId.set(toolCallId, run.id);
		}

		invalidateRun(run.id);
		pi.appendEntry<CompactToolsEntryData>(ENTRY_TYPE, data);
	});

	pi.registerToolRenderer((toolName, next): ToolRenderers | undefined => {
		const base = next();
		const baseUsesSelfShell = base?.renderShell === "self";

		return {
			renderShell: "self",

			renderCall(args, theme, context) {
				toolInvalidators.set(context.toolCallId, context.invalidate);
				const state = context.state as WrapperRenderState;

				if (isToolHidden(context.toolCallId)) {
					state.wrapperBox = undefined;
					return new Container();
				}

				const innerContext: RenderContext = {
					...context,
					lastComponent: state.innerCallComponent,
				};

				const callComponent = base?.renderCall
					? base.renderCall(args, theme, innerContext)
					: createFallbackCallComponent(toolName, args, theme);
				state.innerCallComponent = callComponent;

				if (baseUsesSelfShell) {
					state.wrapperBox = undefined;
					return callComponent;
				}

				const bgFn = context.isPartial
					? (text: string) => theme.bg("toolPendingBg", text)
					: context.isError
						? (text: string) => theme.bg("toolErrorBg", text)
						: (text: string) => theme.bg("toolSuccessBg", text);

				const box = new Box(context.outputPad, 1, bgFn);
				box.addChild(callComponent);
				state.wrapperBox = box;
				return box;
			},

			renderResult(result, options, theme, context) {
				toolInvalidators.set(context.toolCallId, context.invalidate);
				const state = context.state as WrapperRenderState;

				if (isToolHidden(context.toolCallId)) {
					return new Container();
				}

				const innerContext: RenderContext = {
					...context,
					lastComponent: state.innerResultComponent,
				};

				const resultComponent = base?.renderResult
					? base.renderResult(result, options, theme, innerContext)
					: createFallbackResultComponent(result, options, theme, innerContext);
				state.innerResultComponent = resultComponent;

				if (baseUsesSelfShell) {
					return resultComponent;
				}

				if (state.wrapperBox) {
					state.wrapperBox.addChild(resultComponent);
					return new Container();
				}

				return resultComponent;
			},
		};
	});

	pi.registerEntryRenderer<CompactToolsEntryData>(ENTRY_TYPE, (entry, _options, theme) => {
		const data = entry.data;
		if (!data || !data.runId) {
			return undefined;
		}

		compactedRuns.add(data.runId);
		if (Array.isArray(data.toolCallIds)) {
			runToolCallIds.set(data.runId, data.toolCallIds);
			for (const toolCallId of data.toolCallIds) {
				toolCallToRunId.set(toolCallId, data.runId);
			}
		}

		const card = new ToggleSummaryCard(
			data,
			theme,
			() => expandedRuns.has(data.runId),
			() => {
				toggleRun(data.runId);
			},
		);

		let set = cardComponentsByRun.get(data.runId);
		if (!set) {
			set = new Set();
			cardComponentsByRun.set(data.runId, set);
		}
		set.add(card);

		return card;
	});

	pi.registerShortcut("alt+t", {
		description: "Toggle compacted tool calls for the latest run",
		handler: async (ctx) => {
			if (!latestRunId) {
				ctx.ui.notify("No compacted tool calls in this session", "info");
				return;
			}
			const expanded = toggleRun(latestRunId);
			ctx.ui.notify(expanded ? "Expanded tool calls for latest run" : "Compacted tool calls for latest run", "info");
		},
	});

	pi.registerCommand("compact-tools", {
		description: "Toggle compacted tool calls (usage: /compact-tools [all|on|off])",
		handler: async (args, ctx) => {
			const sub = args.trim().toLowerCase();

			if (sub === "on") {
				autoCompactEnabled = true;
				ctx.ui.notify("Auto-compact tool calls enabled", "info");
				return;
			}

			if (sub === "off") {
				autoCompactEnabled = false;
				ctx.ui.notify("Auto-compact tool calls disabled", "info");
				return;
			}

			if (sub === "all") {
				if (compactedRuns.size === 0) {
					ctx.ui.notify("No compacted tool calls in this session", "info");
					return;
				}
				const anyCollapsed = [...compactedRuns].some((id) => !expandedRuns.has(id));
				for (const runId of compactedRuns) {
					if (anyCollapsed) {
						expandedRuns.add(runId);
					} else {
						expandedRuns.delete(runId);
					}
					invalidateRun(runId);
				}
				ctx.ui.notify(anyCollapsed ? "Expanded all compacted runs" : "Compacted all runs", "info");
				return;
			}

			if (!latestRunId) {
				ctx.ui.notify("No compacted tool calls in this session", "info");
				return;
			}

			const expanded = toggleRun(latestRunId);
			ctx.ui.notify(expanded ? "Expanded tool calls for latest run" : "Compacted tool calls for latest run", "info");
		},
	});
}
