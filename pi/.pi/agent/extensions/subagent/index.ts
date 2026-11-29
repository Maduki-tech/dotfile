/**
 * Subagent Extension for Pi
 *
 * Spawns isolated `pi` subprocesses in foreground or background mode, with
 * optional git worktree isolation. When `agent` is omitted, runs a plain
 * general-purpose Pi subprocess that inherits the parent session's model,
 * thinking level, tools, and skills.
 *
 * Tools:
 *   - `subagent`: single, parallel, or chained execution (foreground or background)
 *   - `subagent_tasks`: list, status, wait, cancel, and worktree cleanup for background tasks
 */

import { spawn } from "node:child_process";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import type { AgentToolResult, ThinkingLevel } from "@earendil-works/pi-agent-core";
import type { Message } from "@earendil-works/pi-ai";
import { StringEnum } from "@earendil-works/pi-ai";
import {
	CONFIG_DIR_NAME,
	DEFAULT_MAX_BYTES,
	DEFAULT_MAX_LINES,
	type ExtensionAPI,
	type ExtensionContext,
	formatReadLineRange,
	getAgentDir,
	getMarkdownTheme,
	type JsonAgentSessionEvent,
	truncateHead,
	withFileMutationQueue,
} from "@earendil-works/pi-coding-agent";
import { Container, Markdown, Spacer, Text } from "@earendil-works/pi-tui";
import { Type } from "typebox";
import {
	type AgentConfig,
	type AgentScope,
	type AgentSource,
	DEFAULT_AGENT,
	discoverAgents,
	isDefaultAgentName,
} from "./agents.ts";
import { createSubagentWorktree, removeSubagentWorktree, type WorktreeInfo } from "./worktree.ts";

const MAX_PARALLEL_TASKS = 8;
const MAX_CONCURRENCY = 4;
const MAX_SUBAGENT_DEPTH = 3;
const COLLAPSED_ITEM_COUNT = 8;
const PER_TASK_OUTPUT_CAP = 50 * 1024;
const TRUNCATION_NOTICE_RESERVE = 256;

interface UsageStats {
	input: number;
	output: number;
	cacheRead: number;
	cacheWrite: number;
	cost: number;
	contextTokens: number;
	turns: number;
}

type TaskStatus = "pending" | "running" | "completed" | "failed" | "aborted";

interface SingleResult {
	taskId?: string;
	label?: string;
	agent: string;
	agentSource: AgentSource;
	task: string;
	status: TaskStatus;
	exitCode: number | null;
	terminationSignal?: NodeJS.Signals;
	messages: Message[];
	stderr: string;
	usage: UsageStats;
	model?: string;
	stopReason?: string;
	errorMessage?: string;
	step?: number;
	worktreePath?: string;
	branch?: string;
}

interface SubagentDetails {
	mode: "single" | "parallel" | "chain";
	background?: boolean;
	results: SingleResult[];
	isError?: boolean;
}

interface BackgroundTask {
	id: string;
	label: string;
	agent: string;
	task: string;
	cwd: string;
	startedAt: number;
	finishedAt?: number;
	controller: AbortController;
	result: SingleResult;
	worktree?: WorktreeInfo;
	worktreeCleaned?: boolean;
	promise: Promise<SingleResult>;
}

interface DispatchDefaults {
	model?: string;
	thinkingLevel?: ThinkingLevel;
}

interface ResolvedAgent {
	agent?: AgentConfig;
	available: AgentConfig[];
	cwd: string;
}

type OnUpdateCallback = (partial: AgentToolResult<SubagentDetails>) => void;

type DisplayItem =
	| { type: "text"; text: string }
	| { type: "toolCall"; name: string; args: Record<string, unknown> };

function emptyUsage(): UsageStats {
	return { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, cost: 0, contextTokens: 0, turns: 0 };
}

function formatTokens(count: number): string {
	if (count < 1000) return count.toString();
	if (count < 10000) return `${(count / 1000).toFixed(1)}k`;
	if (count < 1000000) return `${Math.round(count / 1000)}k`;
	return `${(count / 1000000).toFixed(1)}M`;
}

function formatDuration(ms: number): string {
	const totalSec = Math.max(0, Math.round(ms / 1000));
	if (totalSec < 60) return `${totalSec}s`;
	const mins = Math.floor(totalSec / 60);
	const secs = totalSec % 60;
	return `${mins}m${secs}s`;
}

function formatUsageStats(usage: UsageStats, model?: string): string {
	const parts: string[] = [];
	if (usage.turns) parts.push(`${usage.turns} turn${usage.turns > 1 ? "s" : ""}`);
	if (usage.input) parts.push(`↑${formatTokens(usage.input)}`);
	if (usage.output) parts.push(`↓${formatTokens(usage.output)}`);
	if (usage.cacheRead) parts.push(`R${formatTokens(usage.cacheRead)}`);
	if (usage.cacheWrite) parts.push(`W${formatTokens(usage.cacheWrite)}`);
	if (usage.cost) parts.push(`$${usage.cost.toFixed(4)}`);
	if (usage.contextTokens > 0) parts.push(`ctx:${formatTokens(usage.contextTokens)}`);
	if (model) parts.push(model);
	return parts.join(" ");
}

function formatToolCall(
	toolName: string,
	args: Record<string, unknown>,
	themeFg: (color: any, text: string) => string,
): string {
	const shortenPath = (p: string) => {
		const home = os.homedir();
		return p.startsWith(home) ? `~${p.slice(home.length)}` : p;
	};

	switch (toolName) {
		case "bash": {
			const command = (args.command as string) || "...";
			const preview = command.length > 60 ? `${command.slice(0, 60)}...` : command;
			return themeFg("muted", "$ ") + themeFg("toolOutput", preview);
		}
		case "read": {
			const rawPath = (args.file_path || args.path || "...") as string;
			const filePath = shortenPath(rawPath);
			const lineRange = formatReadLineRange(args.offset as number | undefined, args.limit as number | undefined);
			let text = themeFg("accent", filePath);
			if (lineRange) text += themeFg("warning", lineRange);
			return themeFg("muted", "read ") + text;
		}
		case "write": {
			const rawPath = (args.file_path || args.path || "...") as string;
			return themeFg("muted", "write ") + themeFg("accent", shortenPath(rawPath));
		}
		case "edit": {
			const rawPath = (args.file_path || args.path || "...") as string;
			return themeFg("muted", "edit ") + themeFg("accent", shortenPath(rawPath));
		}
		default: {
			const argsStr = JSON.stringify(args);
			const preview = argsStr.length > 50 ? `${argsStr.slice(0, 50)}...` : argsStr;
			return themeFg("accent", toolName) + themeFg("dim", ` ${preview}`);
		}
	}
}

function getFinalOutput(messages: Message[]): string {
	for (let i = messages.length - 1; i >= 0; i--) {
		const msg = messages[i];
		if (msg.role === "assistant") {
			const texts = msg.content.filter((part) => part.type === "text").map((part) => part.text);
			if (texts.length > 0) return texts.join("\n").trim();
		}
	}
	return "";
}

function getDisplayItems(messages: Message[]): DisplayItem[] {
	const items: DisplayItem[] = [];
	for (const msg of messages) {
		if (msg.role === "assistant") {
			for (const part of msg.content) {
				if (part.type === "text") items.push({ type: "text", text: part.text });
				else if (part.type === "toolCall") items.push({ type: "toolCall", name: part.name, args: part.arguments });
			}
		}
	}
	return items;
}

function isFailedResult(result: SingleResult): boolean {
	return result.status === "failed" || result.status === "aborted";
}

function getResultOutput(result: SingleResult): string {
	const output = getFinalOutput(result.messages);
	if (output) return output;
	if (result.errorMessage) return result.errorMessage;
	if (result.stderr.trim()) return result.stderr.trim();
	return "(no output)";
}

function truncateModelOutput(text: string): string {
	const result = truncateHead(text, {
		maxBytes: DEFAULT_MAX_BYTES,
		maxLines: DEFAULT_MAX_LINES,
	});
	if (!result.truncated) return result.content;
	return `${result.content}\n\n[Output truncated: showing ${result.outputLines} of ${result.totalLines} lines]`;
}

function truncateParallelOutput(text: string): string {
	const result = truncateHead(text, {
		maxBytes: PER_TASK_OUTPUT_CAP - TRUNCATION_NOTICE_RESERVE,
		maxLines: DEFAULT_MAX_LINES,
	});
	if (!result.truncated) return result.content;
	return `${result.content}\n\n[Truncated to ${Math.round(PER_TASK_OUTPUT_CAP / 1024)}KB]`;
}

async function mapWithConcurrencyLimit<TIn, TOut>(
	items: TIn[],
	concurrency: number,
	fn: (item: TIn, index: number) => Promise<TOut>,
): Promise<TOut[]> {
	if (items.length === 0) return [];
	const limit = Math.max(1, Math.min(concurrency, items.length));
	const results: TOut[] = new Array(items.length);
	let nextIndex = 0;
	const workers = new Array(limit).fill(null).map(async () => {
		while (true) {
			const current = nextIndex++;
			if (current >= items.length) return;
			results[current] = await fn(items[current], current);
		}
	});
	await Promise.all(workers);
	return results;
}

async function writePromptToTempFile(agentName: string, prompt: string): Promise<{ dir: string; filePath: string }> {
	const tmpDir = await fs.promises.mkdtemp(path.join(os.tmpdir(), "pi-subagent-"));
	const safeName = agentName.replace(/[^\w.-]+/g, "_");
	const filePath = path.join(tmpDir, `prompt-${safeName}.md`);
	await withFileMutationQueue(filePath, async () => {
		await fs.promises.writeFile(filePath, prompt, { encoding: "utf-8", mode: 0o600 });
	});
	return { dir: tmpDir, filePath };
}

function getPiInvocation(args: string[]): { command: string; args: string[] } {
	const currentScript = process.argv[1];
	const isBunVirtualScript =
		currentScript !== undefined &&
		(currentScript.startsWith("/$bunfs/root/") || /^[A-Za-z]:[\\/]~BUN[\\/]root[\\/]/.test(currentScript));
	if (currentScript && !isBunVirtualScript && fs.existsSync(currentScript)) {
		return { command: process.execPath, args: [currentScript, ...args] };
	}

	const execName = path.basename(process.execPath).toLowerCase();
	const isGenericRuntime = /^(node|bun)(\.exe)?$/.test(execName);
	if (!isGenericRuntime) {
		return { command: process.execPath, args };
	}

	return { command: "pi", args };
}

function resolveAgent(defaultCwd: string, scope: AgentScope, name: string | undefined, cwd?: string): ResolvedAgent {
	const effectiveCwd = path.resolve(defaultCwd, cwd ?? ".");
	const discovery = discoverAgents(effectiveCwd, scope);
	if (isDefaultAgentName(name)) {
		return {
			agent: DEFAULT_AGENT,
			available: discovery.agents,
			cwd: effectiveCwd,
		};
	}
	return {
		agent: discovery.agents.find((candidate) => candidate.name === name),
		available: discovery.agents,
		cwd: effectiveCwd,
	};
}

function createUnstartedResult(
	agent: string,
	task: string,
	status: "aborted" | "failed",
	errorMessage?: string,
	meta?: { taskId?: string; label?: string; step?: number; worktreePath?: string; branch?: string },
): SingleResult {
	return {
		taskId: meta?.taskId,
		label: meta?.label,
		agent,
		agentSource: "unknown",
		task,
		status,
		exitCode: null,
		messages: [],
		stderr: "",
		usage: emptyUsage(),
		errorMessage,
		step: meta?.step,
		worktreePath: meta?.worktreePath,
		branch: meta?.branch,
	};
}

interface RunSingleOptions {
	dispatchDefaults: DispatchDefaults;
	resolvedAgent: ResolvedAgent;
	agentName: string;
	task: string;
	modelOverride?: string;
	toolsOverride?: string[];
	taskId?: string;
	label?: string;
	step?: number;
	worktree?: WorktreeInfo;
	signal?: AbortSignal;
	onUpdate?: OnUpdateCallback;
	onProgress?: (result: SingleResult) => void;
	makeDetails?: (results: SingleResult[]) => SubagentDetails;
}

async function runSingleAgent(opts: RunSingleOptions): Promise<SingleResult> {
	const { dispatchDefaults, resolvedAgent, agentName, task, signal, onUpdate, onProgress, makeDetails } = opts;
	const meta = {
		taskId: opts.taskId,
		label: opts.label,
		step: opts.step,
		worktreePath: opts.worktree?.worktreePath,
		branch: opts.worktree?.branch,
	};

	if (signal?.aborted) {
		return createUnstartedResult(agentName, task, "aborted", "Subagent was aborted before starting", meta);
	}

	const currentDepth = Number.parseInt(process.env.PI_SUBAGENT_DEPTH ?? "0", 10) || 0;
	if (currentDepth >= MAX_SUBAGENT_DEPTH) {
		return createUnstartedResult(
			agentName,
			task,
			"failed",
			`Subagent nesting limit reached (max depth ${MAX_SUBAGENT_DEPTH}).`,
			meta,
		);
	}

	const agent = resolvedAgent.agent;
	if (!agent) {
		const available = resolvedAgent.available.map((candidate) => `"${candidate.name}"`).join(", ") || "none";
		return createUnstartedResult(
			agentName,
			task,
			"failed",
			`Unknown agent: "${agentName}". Omit agent for general-purpose mode, or choose from: ${available}.`,
			meta,
		);
	}

	const effectiveCwd = opts.worktree?.worktreePath ?? resolvedAgent.cwd;
	const args: string[] = ["--mode", "json", "-p", "--no-session"];

	const explicitModel = opts.modelOverride ?? agent.model;
	const inheritsDispatchConfig = !explicitModel;
	const model = explicitModel ?? dispatchDefaults.model;
	if (model) args.push("--model", model);
	if (inheritsDispatchConfig && dispatchDefaults.thinkingLevel) {
		args.push("--thinking", dispatchDefaults.thinkingLevel);
	}

	const tools = opts.toolsOverride && opts.toolsOverride.length > 0 ? opts.toolsOverride : agent.tools;
	if (tools && tools.length > 0) args.push("--tools", tools.join(","));

	let tmpPromptDir: string | null = null;
	let tmpPromptPath: string | null = null;

	const currentResult: SingleResult = {
		taskId: opts.taskId,
		label: opts.label,
		agent: agent.name,
		agentSource: agent.source,
		task,
		status: "running",
		exitCode: null,
		messages: [],
		stderr: "",
		usage: emptyUsage(),
		model,
		step: opts.step,
		worktreePath: opts.worktree?.worktreePath,
		branch: opts.worktree?.branch,
	};

	const emitUpdate = () => {
		onProgress?.(currentResult);
		if (onUpdate && makeDetails) {
			onUpdate({
				content: [{ type: "text", text: getFinalOutput(currentResult.messages) || "(running...)" }],
				details: makeDetails([currentResult]),
			});
		}
	};

	try {
		if (agent.systemPrompt.trim()) {
			const tmp = await writePromptToTempFile(agent.name, agent.systemPrompt);
			tmpPromptDir = tmp.dir;
			tmpPromptPath = tmp.filePath;
			args.push("--append-system-prompt", tmpPromptPath);
		}

		if (signal?.aborted) {
			currentResult.status = "aborted";
			currentResult.errorMessage = "Subagent was aborted before starting";
			return currentResult;
		}

		args.push(`Task: ${task}`);
		emitUpdate();

		let wasAborted = false;
		const outcome = await new Promise<{ code: number | null; signal: NodeJS.Signals | null; spawnError?: Error }>(
			(resolve) => {
				const invocation = getPiInvocation(args);
				let settled = false;
				let killTimer: NodeJS.Timeout | undefined;
				let buffer = "";

				const finish = (res: { code: number | null; signal: NodeJS.Signals | null; spawnError?: Error }) => {
					if (settled) return;
					settled = true;
					if (killTimer) clearTimeout(killTimer);
					signal?.removeEventListener("abort", onAbort);
					resolve(res);
				};

				const proc = spawn(invocation.command, invocation.args, {
					cwd: effectiveCwd,
					shell: false,
					stdio: ["ignore", "pipe", "pipe"],
					env: {
						...process.env,
						PI_SUBAGENT_DEPTH: String(currentDepth + 1),
					},
				});

				const processLine = (line: string) => {
					if (!line.trim()) return;
					let event: JsonAgentSessionEvent;
					try {
						event = JSON.parse(line) as JsonAgentSessionEvent;
					} catch {
						return;
					}

					if (event.type === "message_end" && event.message) {
						const msg = event.message as Message;
						currentResult.messages.push(msg);

						if (msg.role === "assistant") {
							currentResult.usage.turns++;
							const usage = msg.usage;
							if (usage) {
								currentResult.usage.input += usage.input || 0;
								currentResult.usage.output += usage.output || 0;
								currentResult.usage.cacheRead += usage.cacheRead || 0;
								currentResult.usage.cacheWrite += usage.cacheWrite || 0;
								currentResult.usage.cost += usage.cost?.total || 0;
								currentResult.usage.contextTokens = usage.totalTokens || 0;
							}
							if (!currentResult.model && msg.model) currentResult.model = msg.model;
							if (msg.stopReason) currentResult.stopReason = msg.stopReason;
							if (msg.errorMessage) currentResult.errorMessage = msg.errorMessage;
						}
						emitUpdate();
					}
				};

				proc.stdout.on("data", (data: Buffer) => {
					buffer += data.toString();
					const lines = buffer.split("\n");
					buffer = lines.pop() || "";
					for (const line of lines) processLine(line);
				});

				proc.stderr.on("data", (data: Buffer) => {
					currentResult.stderr += data.toString();
				});

				proc.on("close", (code, termSignal) => {
					if (buffer.trim()) processLine(buffer);
					finish({ code, signal: termSignal });
				});

				proc.on("error", (err) => {
					finish({ code: null, signal: null, spawnError: err });
				});

				const onAbort = () => {
					wasAborted = true;
					proc.kill("SIGTERM");
					killTimer = setTimeout(() => {
						if (!proc.killed) proc.kill("SIGKILL");
					}, 5000);
				};

				if (signal) {
					if (signal.aborted) onAbort();
					else signal.addEventListener("abort", onAbort, { once: true });
				}
			},
		);

		currentResult.exitCode = outcome.code;
		currentResult.terminationSignal = outcome.signal ?? undefined;

		if (outcome.spawnError) {
			currentResult.status = "failed";
			currentResult.errorMessage = `Failed to spawn pi: ${outcome.spawnError.message}`;
		} else if (wasAborted || signal?.aborted) {
			currentResult.status = "aborted";
			currentResult.errorMessage ||= "Subagent was aborted";
		} else if (outcome.signal) {
			currentResult.status = "failed";
			currentResult.errorMessage ||= `Subagent terminated by signal ${outcome.signal}`;
		} else if (outcome.code !== 0) {
			currentResult.status = "failed";
			currentResult.errorMessage ||= `Subagent exited with code ${outcome.code}`;
		} else if (currentResult.stopReason === "aborted") {
			currentResult.status = "aborted";
		} else if (currentResult.stopReason === "error") {
			currentResult.status = "failed";
		} else {
			currentResult.status = "completed";
		}

		return currentResult;
	} finally {
		if (tmpPromptPath) {
			try {
				fs.unlinkSync(tmpPromptPath);
			} catch {
				/* ignore */
			}
		}
		if (tmpPromptDir) {
			try {
				fs.rmdirSync(tmpPromptDir);
			} catch {
				/* ignore */
			}
		}
	}
}

const TaskItem = Type.Object({
	task: Type.String({ description: "Task prompt to delegate to the subagent" }),
	agent: Type.Optional(
		Type.String({ description: "Optional named agent from agents dir. Omit for a general-purpose Pi subagent." }),
	),
	label: Type.Optional(Type.String({ description: "Short label for display and worktree branch naming" })),
	cwd: Type.Optional(Type.String({ description: "Working directory for the subagent process" })),
	worktree: Type.Optional(
		Type.Boolean({ description: "Run inside a new isolated git worktree on its own branch. Default: false." }),
	),
	baseBranch: Type.Optional(
		Type.String({ description: "Git ref to base the worktree branch on (defaults to HEAD)" }),
	),
	model: Type.Optional(Type.String({ description: "Optional model override (provider/id)" })),
	tools: Type.Optional(Type.Array(Type.String(), { description: "Optional tool allowlist override" })),
});

const ChainItem = Type.Object({
	task: Type.String({ description: "Task prompt with optional {previous} placeholder for prior step output" }),
	agent: Type.Optional(
		Type.String({ description: "Optional named agent from agents dir. Omit for a general-purpose Pi subagent." }),
	),
	label: Type.Optional(Type.String({ description: "Short label for display" })),
	cwd: Type.Optional(Type.String({ description: "Working directory for the subagent process" })),
	model: Type.Optional(Type.String({ description: "Optional model override (provider/id)" })),
	tools: Type.Optional(Type.Array(Type.String(), { description: "Optional tool allowlist override" })),
});

const AgentScopeSchema = StringEnum(["user", "project", "both"] as const, {
	description: 'Which agent directories to search when `agent` is set. Default: "user".',
	default: "user",
});

const SubagentParams = Type.Object({
	task: Type.Optional(Type.String({ description: "Task prompt to delegate (single mode)" })),
	agent: Type.Optional(
		Type.String({ description: "Optional named agent (single mode). Omit for a general-purpose Pi subagent." }),
	),
	label: Type.Optional(Type.String({ description: "Short label for display and worktree branch naming" })),
	cwd: Type.Optional(Type.String({ description: "Working directory for the subagent process (single mode)" })),
	worktree: Type.Optional(
		Type.Boolean({
			description: "Run inside a new isolated git worktree on its own branch (single mode). Default: false.",
		}),
	),
	baseBranch: Type.Optional(
		Type.String({ description: "Git ref to base the worktree branch on (defaults to HEAD)" }),
	),
	model: Type.Optional(Type.String({ description: "Optional model override (provider/id)" })),
	tools: Type.Optional(Type.Array(Type.String(), { description: "Optional tool allowlist override" })),
	tasks: Type.Optional(Type.Array(TaskItem, { description: "Array of tasks to run in parallel" })),
	chain: Type.Optional(Type.Array(ChainItem, { description: "Array of steps to run sequentially with {previous}" })),
	background: Type.Optional(
		Type.Boolean({
			description:
				"Run in the background and return immediately with task ID(s). You are notified automatically when each task completes.",
			default: false,
		}),
	),
	agentScope: Type.Optional(AgentScopeSchema),
	confirmProjectAgents: Type.Optional(
		Type.Boolean({ description: "Prompt before running project-local agents. Default: true.", default: true }),
	),
});

const SubagentTasksParams = Type.Object({
	action: StringEnum(["list", "status", "wait", "cancel", "cleanup"] as const, {
		description: "list all tasks, check status/output, wait for completion, cancel running tasks, or cleanup worktrees",
	}),
	id: Type.Optional(Type.String({ description: "Task ID (e.g. sa-1) for status, wait, cancel, or cleanup" })),
	ids: Type.Optional(Type.Array(Type.String(), { description: "Multiple task IDs for wait, cancel, or cleanup" })),
	all: Type.Optional(Type.Boolean({ description: "Apply cancel or cleanup to all matching tasks" })),
	timeoutSeconds: Type.Optional(Type.Number({ description: "Optional timeout in seconds for wait" })),
});

export default function (pi: ExtensionAPI) {
	const backgroundTasks = new Map<string, BackgroundTask>();
	const worktreeByTaskId = new Map<string, WorktreeInfo>();
	let nextTaskSeq = 1;
	let isShuttingDown = false;
	let latestUiCtx: ExtensionContext | null = null;

	const allocTaskId = () => `sa-${nextTaskSeq++}`;

	const refreshStatus = (ctx?: ExtensionContext | null) => {
		const target = ctx ?? latestUiCtx;
		if (!target?.hasUI) return;
		const running = Array.from(backgroundTasks.values()).filter(
			(t) => t.result.status === "running" || t.result.status === "pending",
		).length;
		if (running > 0) {
			target.ui.setStatus("subagent", `subagents: ${running} running`);
		} else {
			target.ui.setStatus("subagent", undefined);
		}
	};

	const notifyBackgroundCompletion = (bg: BackgroundTask) => {
		if (isShuttingDown) return;
		const res = bg.result;
		const duration = formatDuration((bg.finishedAt ?? Date.now()) - bg.startedAt);
		const usageStr = formatUsageStats(res.usage, res.model);
		const output = truncateParallelOutput(getResultOutput(res));

		const headerLines = [
			`Background subagent ${bg.id} (${bg.label}) ${res.status} in ${duration}.`,
			usageStr ? `Usage: ${usageStr}` : undefined,
			bg.worktree ? `Worktree: ${bg.worktree.worktreePath} (branch: ${bg.worktree.branch})` : undefined,
		].filter(Boolean);

		pi.sendMessage(
			{
				customType: "subagent-complete",
				content: `${headerLines.join("\n")}\n\n${output}`,
				display: true,
				details: {
					taskId: bg.id,
					label: bg.label,
					status: res.status,
					duration,
					usageStr,
					worktreePath: bg.worktree?.worktreePath,
					branch: bg.worktree?.branch,
				},
			},
			{ deliverAs: "followUp", triggerTurn: true },
		);
	};

	pi.on("session_start", (_event, ctx) => {
		isShuttingDown = false;
		latestUiCtx = ctx;
		refreshStatus(ctx);
	});

	pi.on("session_shutdown", async (_event, ctx) => {
		isShuttingDown = true;
		for (const bg of backgroundTasks.values()) {
			if (bg.result.status === "running" || bg.result.status === "pending") {
				bg.controller.abort();
			}
		}
		if (ctx.hasUI) ctx.ui.setStatus("subagent", undefined);
		backgroundTasks.clear();
		latestUiCtx = null;
	});

	pi.on("tool_result", (event) => {
		if (event.toolName !== "subagent") return;
		const details = event.details as SubagentDetails | undefined;
		if (details?.isError) return { isError: true };
	});

	pi.registerMessageRenderer("subagent-complete", (message, { expanded }, theme) => {
		const details = (message.details ?? {}) as {
			taskId?: string;
			label?: string;
			status?: TaskStatus;
			duration?: string;
			usageStr?: string;
			worktreePath?: string;
			branch?: string;
		};
		const icon = details.status === "completed" ? theme.fg("success", "✓") : theme.fg("error", "✗");
		const title = `${icon} ${theme.fg("toolTitle", theme.bold(`subagent ${details.taskId ?? ""}`))} ${theme.fg("accent", details.label ?? "")} ${theme.fg("muted", `[${details.status ?? "done"}${details.duration ? ` ${details.duration}` : ""}]`)}`;
		if (!expanded) {
			const extra = details.branch ? `\n  ${theme.fg("dim", `branch: ${details.branch}`)}` : "";
			return new Text(`${title}${extra}`, 0, 0);
		}
		const container = new Container();
		container.addChild(new Text(title, 0, 0));
		if (details.usageStr) container.addChild(new Text(theme.fg("dim", details.usageStr), 0, 0));
		if (details.worktreePath) {
			container.addChild(new Text(theme.fg("dim", `${details.worktreePath} (${details.branch})`), 0, 0));
		}
		container.addChild(new Spacer(1));
		container.addChild(new Markdown(typeof message.content === "string" ? message.content : "", 0, 0, getMarkdownTheme()));
		return container;
	});

	const confirmProjectAgentsIfNeeded = async (
		ctx: ExtensionContext,
		agentScope: AgentScope,
		confirmProjectAgents: boolean,
		selectedAgents: ResolvedAgent[],
	): Promise<boolean> => {
		if ((agentScope !== "project" && agentScope !== "both") || !confirmProjectAgents || !ctx.hasUI) {
			return true;
		}
		const discovery = discoverAgents(ctx.cwd, agentScope);
		const projectAgentsByPath = new Map<string, AgentConfig>();
		for (const resolved of selectedAgents) {
			if (resolved.agent?.source === "project" && resolved.agent.filePath) {
				projectAgentsByPath.set(resolved.agent.filePath, resolved.agent);
			}
		}
		const trustedProjectAgentsDir =
			ctx.isProjectTrusted() && discovery.projectAgentsDir
				? fs.realpathSync(discovery.projectAgentsDir)
				: undefined;
		const projectAgentsRequested = Array.from(projectAgentsByPath.values()).filter(
			(agent) =>
				!agent.filePath ||
				!trustedProjectAgentsDir ||
				fs.realpathSync(path.dirname(agent.filePath)) !== trustedProjectAgentsDir,
		);
		if (projectAgentsRequested.length === 0) return true;
		const sources = projectAgentsRequested.map((agent) => `- ${agent.name}: ${agent.filePath}`).join("\n");
		return ctx.ui.confirm(
			"Run project-local agents?",
			`Sources:\n${sources}\n\nProject agents are repo-controlled. Only continue for trusted repositories.`,
		);
	};

	const spawnBackgroundTask = async (
		ctx: ExtensionContext,
		dispatchDefaults: DispatchDefaults,
		resolved: ResolvedAgent,
		spec: {
			task: string;
			agent?: string;
			label?: string;
			worktree?: boolean;
			baseBranch?: string;
			model?: string;
			tools?: string[];
		},
	): Promise<BackgroundTask> => {
		const id = allocTaskId();
		const agentName = resolved.agent?.name ?? spec.agent ?? "default";
		const label = spec.label?.trim() || (agentName !== "default" ? agentName : spec.task.slice(0, 32).replace(/\s+/g, " "));

		let worktree: WorktreeInfo | undefined;
		if (spec.worktree) {
			worktree = await createSubagentWorktree(resolved.cwd, id, {
				baseBranch: spec.baseBranch,
				label: spec.label,
			});
			worktreeByTaskId.set(id, worktree);
		}

		const controller = new AbortController();
		const initialResult: SingleResult = {
			taskId: id,
			label,
			agent: agentName,
			agentSource: resolved.agent?.source ?? "unknown",
			task: spec.task,
			status: "running",
			exitCode: null,
			messages: [],
			stderr: "",
			usage: emptyUsage(),
			model: spec.model ?? resolved.agent?.model ?? dispatchDefaults.model,
			worktreePath: worktree?.worktreePath,
			branch: worktree?.branch,
		};

		const bg: BackgroundTask = {
			id,
			label,
			agent: agentName,
			task: spec.task,
			cwd: worktree?.worktreePath ?? resolved.cwd,
			startedAt: Date.now(),
			controller,
			result: initialResult,
			worktree,
			promise: Promise.resolve(initialResult),
		};

		backgroundTasks.set(id, bg);
		refreshStatus(ctx);

		bg.promise = runSingleAgent({
			dispatchDefaults,
			resolvedAgent: resolved,
			agentName,
			task: spec.task,
			modelOverride: spec.model,
			toolsOverride: spec.tools,
			taskId: id,
			label,
			worktree,
			signal: controller.signal,
			onProgress: (partial) => {
				bg.result = partial;
			},
		}).then((finalResult) => {
			bg.result = finalResult;
			bg.finishedAt = Date.now();
			refreshStatus();
			notifyBackgroundCompletion(bg);
			return finalResult;
		});

		return bg;
	};

	pi.registerTool({
		name: "subagent",
		label: "Subagent",
		description: [
			"Delegate tasks to isolated Pi subagents.",
			"Modes: single (task), parallel (tasks array), chain (sequential steps with {previous}).",
			"Omit `agent` to spawn a general-purpose Pi subagent with full tools, skills, and the active model.",
			"Set `background: true` to run asynchronously and receive automatic completion notifications.",
			"Set `worktree: true` to isolate edits in a fresh git worktree and branch.",
			`Optional named agents are loaded from ${path.join(getAgentDir(), "agents")} (or ${CONFIG_DIR_NAME}/agents with agentScope: "both").`,
		].join(" "),
		parameters: SubagentParams,

		async execute(_toolCallId, params, signal, onUpdate, ctx) {
			latestUiCtx = ctx;
			const agentScope: AgentScope = (params.agentScope as AgentScope | undefined) ?? "user";
			const dispatchDefaults: DispatchDefaults = {
				model: ctx.model ? `${ctx.model.provider}/${ctx.model.id}` : undefined,
				thinkingLevel: ctx.thinkingLevel,
			};
			const confirmProjectAgents = params.confirmProjectAgents ?? true;

			const hasChain = (params.chain?.length ?? 0) > 0;
			const hasTasks = (params.tasks?.length ?? 0) > 0;
			const hasSingle = Boolean(params.task);
			const modeCount = Number(hasChain) + Number(hasTasks) + Number(hasSingle);

			const makeDetails =
				(mode: "single" | "parallel" | "chain", forceError = false, background = false) =>
				(results: SingleResult[]): SubagentDetails => ({
					mode,
					background,
					results,
					isError: forceError || results.some(isFailedResult),
				});

			if (modeCount !== 1) {
				return {
					content: [
						{
							type: "text",
							text: "Invalid parameters. Provide exactly one of: `task` (single), `tasks` (parallel), or `chain` (sequential).",
						},
					],
					details: makeDetails("single", true)([]),
				};
			}

			const resolvedChain = (params.chain ?? []).map((step) =>
				resolveAgent(ctx.cwd, agentScope, step.agent, step.cwd),
			);
			const resolvedTasks = (params.tasks ?? []).map((t) => resolveAgent(ctx.cwd, agentScope, t.agent, t.cwd));
			const resolvedSingle = hasSingle ? resolveAgent(ctx.cwd, agentScope, params.agent, params.cwd) : undefined;

			const selected = hasChain ? resolvedChain : hasTasks ? resolvedTasks : resolvedSingle ? [resolvedSingle] : [];
			const approved = await confirmProjectAgentsIfNeeded(ctx, agentScope, confirmProjectAgents, selected);
			if (!approved) {
				return {
					content: [{ type: "text", text: "Canceled: project-local agents not approved." }],
					details: makeDetails(hasChain ? "chain" : hasTasks ? "parallel" : "single")([]),
				};
			}

			// Background mode (single or parallel)
			if (params.background) {
				if (hasChain) {
					return {
						content: [{ type: "text", text: "Background mode supports `task` or `tasks`, not `chain`." }],
						details: makeDetails("chain", true, true)([]),
					};
				}

				if (params.tasks && params.tasks.length > 0) {
					if (params.tasks.length > MAX_PARALLEL_TASKS) {
						return {
							content: [
								{
									type: "text",
									text: `Too many parallel tasks (${params.tasks.length}). Max is ${MAX_PARALLEL_TASKS}.`,
								},
							],
							details: makeDetails("parallel", true, true)([]),
						};
					}

					const launched: BackgroundTask[] = [];
					for (let i = 0; i < params.tasks.length; i++) {
						const t = params.tasks[i];
						launched.push(await spawnBackgroundTask(ctx, dispatchDefaults, resolvedTasks[i], t));
					}

					const lines = launched.map((bg) => {
						const wt = bg.worktree ? ` | worktree: ${bg.worktree.worktreePath} (${bg.worktree.branch})` : "";
						return `- ${bg.id} (${bg.label}): running${wt}`;
					});
					return {
						content: [
							{
								type: "text",
								text: `Started ${launched.length} background subagent(s). You will be notified as each finishes.\n${lines.join("\n")}`,
							},
						],
						details: makeDetails("parallel", false, true)(launched.map((b) => b.result)),
					};
				}

				if (hasSingle && params.task && resolvedSingle) {
					const bg = await spawnBackgroundTask(ctx, dispatchDefaults, resolvedSingle, {
						task: params.task,
						agent: params.agent,
						label: params.label,
						worktree: params.worktree,
						baseBranch: params.baseBranch,
						model: params.model,
						tools: params.tools,
					});
					const wt = bg.worktree ? `\nWorktree: ${bg.worktree.worktreePath} (branch: ${bg.worktree.branch})` : "";
					return {
						content: [
							{
								type: "text",
								text: `Started background subagent ${bg.id} (${bg.label}). You will be notified automatically when it completes.${wt}`,
							},
						],
						details: makeDetails("single", false, true)([bg.result]),
					};
				}
			}

			// Foreground chain mode
			if (params.chain && params.chain.length > 0) {
				const results: SingleResult[] = [];
				let previousOutput = "";

				for (let i = 0; i < params.chain.length; i++) {
					const step = params.chain[i];
					const taskWithContext = step.task.replace(/\{previous\}/g, previousOutput);
					const agentName = resolvedChain[i].agent?.name ?? step.agent ?? "default";

					const chainUpdate: OnUpdateCallback | undefined = onUpdate
						? (partial) => {
								const currentResult = partial.details?.results[0];
								if (currentResult) {
									onUpdate({
										content: partial.content,
										details: makeDetails("chain")([...results, currentResult]),
									});
								}
							}
						: undefined;

					const result = await runSingleAgent({
						dispatchDefaults,
						resolvedAgent: resolvedChain[i],
						agentName,
						task: taskWithContext,
						modelOverride: step.model,
						toolsOverride: step.tools,
						label: step.label,
						step: i + 1,
						signal,
						onUpdate: chainUpdate,
						makeDetails: makeDetails("chain"),
					});
					results.push(result);

					if (isFailedResult(result)) {
						const errorMsg = getResultOutput(result);
						return {
							content: [
								{
									type: "text",
									text: truncateModelOutput(`Chain stopped at step ${i + 1} (${agentName}): ${errorMsg}`),
								},
							],
							details: makeDetails("chain")(results),
						};
					}
					previousOutput = getFinalOutput(result.messages);
				}

				return {
					content: [
						{
							type: "text",
							text: truncateModelOutput(getFinalOutput(results[results.length - 1].messages) || "(no output)"),
						},
					],
					details: makeDetails("chain")(results),
				};
			}

			// Foreground parallel mode
			if (params.tasks && params.tasks.length > 0) {
				if (params.tasks.length > MAX_PARALLEL_TASKS) {
					return {
						content: [
							{
								type: "text",
								text: `Too many parallel tasks (${params.tasks.length}). Max is ${MAX_PARALLEL_TASKS}.`,
							},
						],
						details: makeDetails("parallel", true)([]),
					};
				}

				const allResults: SingleResult[] = params.tasks.map((t, i) => ({
					label: t.label,
					agent: resolvedTasks[i].agent?.name ?? t.agent ?? "default",
					agentSource: resolvedTasks[i].agent?.source ?? "unknown",
					task: t.task,
					status: "pending",
					exitCode: null,
					messages: [],
					stderr: "",
					usage: emptyUsage(),
				}));

				const emitParallelUpdate = () => {
					if (!onUpdate) return;
					const running = allResults.filter((r) => r.status === "running").length;
					const pending = allResults.filter((r) => r.status === "pending").length;
					const done = allResults.length - running - pending;
					onUpdate({
						content: [
							{
								type: "text",
								text: `Parallel: ${done}/${allResults.length} done, ${running} running, ${pending} pending...`,
							},
						],
						details: makeDetails("parallel")([...allResults]),
					});
				};

				const results = await mapWithConcurrencyLimit(params.tasks, MAX_CONCURRENCY, async (t, index) => {
					const taskId = allocTaskId();
					let worktree: WorktreeInfo | undefined;
					if (t.worktree) {
						worktree = await createSubagentWorktree(resolvedTasks[index].cwd, taskId, {
							baseBranch: t.baseBranch,
							label: t.label,
						});
						worktreeByTaskId.set(taskId, worktree);
					}
					const agentName = resolvedTasks[index].agent?.name ?? t.agent ?? "default";
					const result = await runSingleAgent({
						dispatchDefaults,
						resolvedAgent: resolvedTasks[index],
						agentName,
						task: t.task,
						modelOverride: t.model,
						toolsOverride: t.tools,
						taskId,
						label: t.label,
						worktree,
						signal,
						onUpdate: (partial) => {
							if (partial.details?.results[0]) {
								allResults[index] = partial.details.results[0];
								emitParallelUpdate();
							}
						},
						makeDetails: makeDetails("parallel"),
					});
					allResults[index] = result;
					emitParallelUpdate();
					return result;
				});

				const successCount = results.filter((r) => !isFailedResult(r)).length;
				const summaries = results.map((r) => {
					const output = truncateParallelOutput(getResultOutput(r));
					const heading = r.label || r.agent;
					const wt = r.branch ? ` (branch: ${r.branch}, worktree: ${r.worktreePath})` : "";
					return `### [${heading}] ${r.status}${wt}\n\n${output}`;
				});

				return {
					content: [
						{
							type: "text",
							text: `Parallel: ${successCount}/${results.length} succeeded\n\n${summaries.join("\n\n---\n\n")}`,
						},
					],
					details: makeDetails("parallel")(results),
				};
			}

			// Foreground single mode
			if (hasSingle && params.task && resolvedSingle) {
				const taskId = allocTaskId();
				let worktree: WorktreeInfo | undefined;
				if (params.worktree) {
					worktree = await createSubagentWorktree(resolvedSingle.cwd, taskId, {
						baseBranch: params.baseBranch,
						label: params.label,
					});
					worktreeByTaskId.set(taskId, worktree);
				}

				const agentName = resolvedSingle.agent?.name ?? params.agent ?? "default";
				const result = await runSingleAgent({
					dispatchDefaults,
					resolvedAgent: resolvedSingle,
					agentName,
					task: params.task,
					modelOverride: params.model,
					toolsOverride: params.tools,
					taskId,
					label: params.label,
					worktree,
					signal,
					onUpdate,
					makeDetails: makeDetails("single"),
				});

				const wtNote = worktree ? `\n\n[Worktree: ${worktree.worktreePath} | branch: ${worktree.branch} | taskId: ${taskId}]` : "";
				const body = getResultOutput(result);
				return {
					content: [{ type: "text", text: truncateModelOutput(`${body}${wtNote}`) }],
					details: makeDetails("single")([result]),
				};
			}

			return {
				content: [{ type: "text", text: "Invalid parameters." }],
				details: makeDetails("single", true)([]),
			};
		},

		renderCall(args, theme, _context) {
			const bgBadge = args.background ? theme.fg("warning", " [bg]") : "";
			if (args.chain && args.chain.length > 0) {
				let text =
					theme.fg("toolTitle", theme.bold("subagent ")) +
					theme.fg("accent", `chain (${args.chain.length} steps)`) +
					bgBadge;
				for (let i = 0; i < Math.min(args.chain.length, 3); i++) {
					const step = args.chain[i];
					const cleanTask = step.task.replace(/\{previous\}/g, "").trim();
					const preview = cleanTask.length > 50 ? `${cleanTask.slice(0, 50)}...` : cleanTask;
					const tag = step.label || step.agent || "default";
					text += `\n  ${theme.fg("muted", `${i + 1}.`)} ${theme.fg("accent", tag)} ${theme.fg("dim", preview)}`;
				}
				if (args.chain.length > 3) text += `\n  ${theme.fg("muted", `... +${args.chain.length - 3} more`)}`;
				return new Text(text, 0, 0);
			}
			if (args.tasks && args.tasks.length > 0) {
				let text =
					theme.fg("toolTitle", theme.bold("subagent ")) +
					theme.fg("accent", `parallel (${args.tasks.length} tasks)`) +
					bgBadge;
				for (const t of args.tasks.slice(0, 4)) {
					const preview = t.task.length > 48 ? `${t.task.slice(0, 48)}...` : t.task;
					const tag = t.label || t.agent || "default";
					const wt = t.worktree ? theme.fg("muted", " [wt]") : "";
					text += `\n  ${theme.fg("accent", tag)}${wt} ${theme.fg("dim", preview)}`;
				}
				if (args.tasks.length > 4) text += `\n  ${theme.fg("muted", `... +${args.tasks.length - 4} more`)}`;
				return new Text(text, 0, 0);
			}
			const tag = args.label || args.agent || "default";
			const wtBadge = args.worktree ? theme.fg("muted", " [wt]") : "";
			const preview = args.task ? (args.task.length > 60 ? `${args.task.slice(0, 60)}...` : args.task) : "...";
			const text =
				theme.fg("toolTitle", theme.bold("subagent ")) +
				theme.fg("accent", tag) +
				wtBadge +
				bgBadge +
				`\n  ${theme.fg("dim", preview)}`;
			return new Text(text, 0, 0);
		},

		renderResult(result, { expanded }, theme, _context) {
			const details = result.details as SubagentDetails | undefined;
			if (!details || details.results.length === 0) {
				const text = result.content[0];
				return new Text(text?.type === "text" ? text.text : "(no output)", 0, 0);
			}

			const mdTheme = getMarkdownTheme();

			const resultIcon = (child: SingleResult): string => {
				if (child.status === "pending" || child.status === "running") return theme.fg("warning", "⏳");
				if (isFailedResult(child)) return theme.fg("error", "✗");
				return theme.fg("success", "✓");
			};

			const renderItems = (items: DisplayItem[], limit?: number) => {
				const toShow = limit ? items.slice(-limit) : items;
				const skipped = limit && items.length > limit ? items.length - limit : 0;
				let text = "";
				if (skipped > 0) text += theme.fg("muted", `... ${skipped} earlier items\n`);
				for (const item of toShow) {
					if (item.type === "text") {
						const preview = expanded ? item.text : item.text.split("\n").slice(0, 3).join("\n");
						text += `${theme.fg("toolOutput", preview)}\n`;
					} else {
						text += `${theme.fg("muted", "→ ") + formatToolCall(item.name, item.args, theme.fg.bind(theme))}\n`;
					}
				}
				return text.trimEnd();
			};

			if (details.background) {
				const text = result.content[0];
				return new Text(text?.type === "text" ? text.text : "(launched)", 0, 0);
			}

			if (details.mode === "single" && details.results.length === 1) {
				const r = details.results[0];
				const heading = r.label || r.agent;
				const header = `${resultIcon(r)} ${theme.fg("toolTitle", theme.bold(heading))}${r.branch ? theme.fg("muted", ` (${r.branch})`) : ""}`;
				const usageStr = formatUsageStats(r.usage, r.model);

				if (expanded) {
					const container = new Container();
					container.addChild(new Text(header, 0, 0));
					if (r.errorMessage) container.addChild(new Text(theme.fg("error", `Error: ${r.errorMessage}`), 0, 0));
					if (r.worktreePath) container.addChild(new Text(theme.fg("dim", `Worktree: ${r.worktreePath}`), 0, 0));
					container.addChild(new Spacer(1));
					const finalOutput = getFinalOutput(r.messages);
					if (finalOutput) {
						container.addChild(new Markdown(finalOutput, 0, 0, mdTheme));
					} else {
						container.addChild(new Text(theme.fg("muted", "(no output)"), 0, 0));
					}
					if (usageStr) {
						container.addChild(new Spacer(1));
						container.addChild(new Text(theme.fg("dim", usageStr), 0, 0));
					}
					return container;
				}

				const items = getDisplayItems(r.messages);
				let text = header;
				if (items.length > 0) text += `\n${renderItems(items, COLLAPSED_ITEM_COUNT)}`;
				if (usageStr) text += `\n${theme.fg("dim", usageStr)}`;
				return new Text(text, 0, 0);
			}

			const container = new Container();
			const doneCount = details.results.filter((r) => r.status === "completed").length;
			container.addChild(
				new Text(
					`${theme.fg("toolTitle", theme.bold(`subagent ${details.mode}`))} ${theme.fg("muted", `(${doneCount}/${details.results.length} ok)`)}`,
					0,
					0,
				),
			);

			for (const r of details.results) {
				const heading = r.label || r.agent;
				const usageStr = formatUsageStats(r.usage, r.model);
				const line = `${resultIcon(r)} ${theme.fg("accent", heading)}${r.branch ? theme.fg("muted", ` [${r.branch}]`) : ""}${usageStr ? theme.fg("dim", ` ${usageStr}`) : ""}`;
				container.addChild(new Text(line, 0, 0));
				if (expanded) {
					const out = getResultOutput(r);
					container.addChild(new Markdown(out, 0, 0, mdTheme));
					container.addChild(new Spacer(1));
				}
			}
			return container;
		},
	});

	pi.registerTool({
		name: "subagent_tasks",
		label: "Subagent Tasks",
		description:
			"Inspect, wait on, cancel, or clean up worktrees for background subagents started with `subagent`.",
		parameters: SubagentTasksParams,

		async execute(_toolCallId, params, signal, _onUpdate, ctx) {
			latestUiCtx = ctx;

			if (params.action === "list") {
				if (backgroundTasks.size === 0 && worktreeByTaskId.size === 0) {
					return { content: [{ type: "text", text: "No background subagents or tracked worktrees." }], details: {} };
				}
				const lines: string[] = [];
				for (const bg of backgroundTasks.values()) {
					const elapsed = formatDuration((bg.finishedAt ?? Date.now()) - bg.startedAt);
					const usage = formatUsageStats(bg.result.usage, bg.result.model);
					const wt = bg.worktree
						? ` | worktree: ${bg.worktree.worktreePath} (${bg.worktree.branch}${bg.worktreeCleaned ? ", cleaned" : ""})`
						: "";
					lines.push(`- ${bg.id} [${bg.result.status}] (${bg.label}) ${elapsed}${usage ? ` | ${usage}` : ""}${wt}`);
				}
				for (const [id, wt] of worktreeByTaskId.entries()) {
					if (!backgroundTasks.has(id)) {
						lines.push(`- ${id} [worktree] ${wt.worktreePath} (${wt.branch})`);
					}
				}
				return { content: [{ type: "text", text: lines.join("\n") }], details: {} };
			}

			if (params.action === "status") {
				if (!params.id) {
					return { content: [{ type: "text", text: "Provide `id` for status." }], details: {} };
				}
				const bg = backgroundTasks.get(params.id);
				if (!bg) {
					return { content: [{ type: "text", text: `Unknown subagent task: ${params.id}` }], details: {} };
				}
				const elapsed = formatDuration((bg.finishedAt ?? Date.now()) - bg.startedAt);
				const usage = formatUsageStats(bg.result.usage, bg.result.model);
				const wt = bg.worktree ? `\nWorktree: ${bg.worktree.worktreePath} (branch: ${bg.worktree.branch})` : "";
				const out = truncateModelOutput(getResultOutput(bg.result));
				return {
					content: [
						{
							type: "text",
							text: `${bg.id} (${bg.label}): ${bg.result.status} (${elapsed})${usage ? `\nUsage: ${usage}` : ""}${wt}\n\n${out}`,
						},
					],
					details: {},
				};
			}

			if (params.action === "wait") {
				const targetIds = params.ids?.length
					? params.ids
					: params.id
						? [params.id]
						: Array.from(backgroundTasks.values())
								.filter((t) => t.result.status === "running" || t.result.status === "pending")
								.map((t) => t.id);

				if (targetIds.length === 0) {
					return { content: [{ type: "text", text: "No running background subagents to wait for." }], details: {} };
				}

				const targets: BackgroundTask[] = [];
				for (const id of targetIds) {
					const bg = backgroundTasks.get(id);
					if (bg) targets.push(bg);
				}
				if (targets.length === 0) {
					return { content: [{ type: "text", text: `Unknown subagent task id(s): ${targetIds.join(", ")}` }], details: {} };
				}

				const allDone = Promise.all(targets.map((t) => t.promise));
				const racers: Promise<unknown>[] = [allDone];
				let timeoutHandle: NodeJS.Timeout | undefined;
				let timedOut = false;

				if (params.timeoutSeconds && params.timeoutSeconds > 0) {
					racers.push(
						new Promise<void>((resolve) => {
							timeoutHandle = setTimeout(() => {
								timedOut = true;
								resolve();
							}, params.timeoutSeconds! * 1000);
						}),
					);
				}

				if (signal) {
					racers.push(
						new Promise<void>((resolve) => {
							if (signal.aborted) resolve();
							else signal.addEventListener("abort", () => resolve(), { once: true });
						}),
					);
				}

				await Promise.race(racers);
				if (timeoutHandle) clearTimeout(timeoutHandle);

				const summaries = targets.map((bg) => {
					const wt = bg.worktree ? ` (branch: ${bg.worktree.branch}, worktree: ${bg.worktree.worktreePath})` : "";
					const out = truncateParallelOutput(getResultOutput(bg.result));
					return `### ${bg.id} (${bg.label}) [${bg.result.status}]${wt}\n\n${out}`;
				});

				const prefix = timedOut ? "Wait timed out before all tasks finished.\n\n" : "";
				return {
					content: [{ type: "text", text: `${prefix}${summaries.join("\n\n---\n\n")}` }],
					details: {},
				};
			}

			if (params.action === "cancel") {
				const targetIds = params.all
					? Array.from(backgroundTasks.keys())
					: params.ids?.length
						? params.ids
						: params.id
							? [params.id]
							: [];
				if (targetIds.length === 0) {
					return { content: [{ type: "text", text: "Provide `id`, `ids`, or `all: true` to cancel." }], details: {} };
				}
				const canceled: string[] = [];
				for (const id of targetIds) {
					const bg = backgroundTasks.get(id);
					if (bg && (bg.result.status === "running" || bg.result.status === "pending")) {
						bg.controller.abort();
						canceled.push(id);
					}
				}
				refreshStatus(ctx);
				return {
					content: [
						{
							type: "text",
							text: canceled.length > 0 ? `Canceled: ${canceled.join(", ")}` : "No running tasks matched.",
						},
					],
					details: {},
				};
			}

			if (params.action === "cleanup") {
				const targetIds = params.all
					? Array.from(worktreeByTaskId.keys())
					: params.ids?.length
						? params.ids
						: params.id
							? [params.id]
							: [];
				if (targetIds.length === 0) {
					return { content: [{ type: "text", text: "Provide `id`, `ids`, or `all: true` to cleanup worktrees." }], details: {} };
				}
				const cleaned: string[] = [];
				const skipped: string[] = [];
				for (const id of targetIds) {
					const bg = backgroundTasks.get(id);
					if (bg && (bg.result.status === "running" || bg.result.status === "pending")) {
						skipped.push(`${id} (still running)`);
						continue;
					}
					const wt = worktreeByTaskId.get(id);
					if (!wt) continue;
					await removeSubagentWorktree(wt);
					worktreeByTaskId.delete(id);
					if (bg) bg.worktreeCleaned = true;
					cleaned.push(`${id} (${wt.branch})`);
				}
				const parts: string[] = [];
				if (cleaned.length > 0) parts.push(`Removed worktrees: ${cleaned.join(", ")}`);
				if (skipped.length > 0) parts.push(`Skipped: ${skipped.join(", ")}`);
				if (parts.length === 0) parts.push("No tracked worktrees matched.");
				return { content: [{ type: "text", text: parts.join("\n") }], details: {} };
			}

			return { content: [{ type: "text", text: "Unknown action." }], details: {} };
		},
	});
}
