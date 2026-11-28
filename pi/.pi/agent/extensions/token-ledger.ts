/**
 * Token Ledger Extension for Pi
 *
 * Bridges Pi to /home/maduki/Projects/token-ledger:
 * - /tokens       -> interactive TUI overlay (projects -> sessions -> session detail)
 * - /tokens web   -> starts the local Svelte + Three.js dashboard at http://127.0.0.1:4610
 * - /tokens pi|claude|all -> opens the overlay filtered to that source
 */

import type { ExtensionAPI, ExtensionCommandContext, Theme } from "@earendil-works/pi-coding-agent";
import { matchesKey, truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { execFile, spawn } from "node:child_process";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { promisify } from "node:util";

const execFileAsync = promisify(execFile);

const LEDGER_ROOT = process.env.TOKEN_LEDGER_DIR || join(homedir(), "Projects", "token-ledger");
const USAGE_SCRIPT = join(LEDGER_ROOT, "scripts", "usage.py");
const SERVER_SCRIPT = join(LEDGER_ROOT, "scripts", "server.py");
const PORT = process.env.TOKEN_LEDGER_PORT || "4610";
const WEB_URL = `http://127.0.0.1:${PORT}`;

type SourceFilter = "all" | "pi" | "claude";
const SOURCES: SourceFilter[] = ["all", "pi", "claude"];
const WINDOWS = [
	{ hours: 24, label: "24h", key: "1" },
	{ hours: 72, label: "3d", key: "2" },
	{ hours: 168, label: "7d", key: "3" },
	{ hours: 720, label: "30d", key: "4" },
];

type UsageSummary = {
	input: number;
	output: number;
	cacheWrite: number;
	cacheRead: number;
	total: number;
	cost: number;
	requests: number;
};

type ProjectRow = {
	key: string;
	name: string;
	cwd: string;
	isGit: boolean;
	sources?: string[];
	sessions: number;
	last: number;
	usage: UsageSummary;
};

type SessionRow = {
	id: string;
	dir: string;
	source?: string;
	title: string;
	cwd: string;
	branch: string;
	start: number;
	end: number;
	tools: number;
	models: string[];
	usage: UsageSummary;
};

type SessionDetail = {
	id: string;
	source?: string;
	title: string;
	prompt: string;
	cwd: string;
	branch: string;
	start: number;
	end: number;
	usage: UsageSummary;
	models: Array<{ model: string } & UsageSummary>;
	breakdown: Array<{ key: string; label: string; cost: number }>;
	toolStats: Array<{ tool: string; n: number; cost: number; outTok: number; resultTok: number; carryTok: number }>;
	skills: Array<[string, number]>;
	errors: number;
	calls: Array<{ id: string; ts: number; tool: string; target: string; error: boolean; ms: number; cost: number }>;
};

function fmtTokens(n: number): string {
	if (n >= 1e9) return `${(n / 1e9).toFixed(2)}B`;
	if (n >= 1e6) return `${(n / 1e6).toFixed(1)}M`;
	if (n >= 1e3) return `${(n / 1e3).toFixed(1)}k`;
	return String(n);
}

function fmtCost(n: number): string {
	return `$${n.toFixed(n > 0 && n < 0.1 ? 3 : 2)}`;
}

function fmtAgo(tsSec: number): string {
	const s = Math.max(0, Date.now() / 1000 - tsSec);
	if (s < 90) return "just now";
	if (s < 3600) return `${Math.round(s / 60)}m ago`;
	if (s < 86400) return `${Math.round(s / 3600)}h ago`;
	return `${Math.round(s / 86400)}d ago`;
}

function fmtDur(sec: number): string {
	if (sec < 60) return `${Math.round(sec)}s`;
	if (sec < 3600) return `${Math.round(sec / 60)}m`;
	return `${Math.floor(sec / 3600)}h${String(Math.round((sec % 3600) / 60)).padStart(2, "0")}`;
}

function padRight(s: string, width: number): string {
	const t = truncateToWidth(s, width);
	const rem = Math.max(0, width - visibleWidth(t));
	return t + " ".repeat(rem);
}

function padLeft(s: string, width: number): string {
	const t = truncateToWidth(s, width);
	const rem = Math.max(0, width - visibleWidth(t));
	return " ".repeat(rem) + t;
}

function bar(part: number, whole: number, width: number): string {
	const filled = whole > 0 ? Math.min(width, Math.max(0, Math.round((part / whole) * width))) : 0;
	return "█".repeat(filled) + "░".repeat(width - filled);
}

async function runUsage<T>(args: string[]): Promise<T> {
	const { stdout } = await execFileAsync("python3", [USAGE_SCRIPT, ...args], {
		maxBuffer: 32 * 1024 * 1024,
		timeout: 60_000,
	});
	return JSON.parse(stdout) as T;
}

function launchWebDashboard(): void {
	const script =
		'if command -v setsid >/dev/null; then setsid -f python3 "$0"; else nohup python3 "$0" & fi >/dev/null 2>&1 </dev/null;' +
		' sleep 0.4; { xdg-open "$1" || open "$1"; } >/dev/null 2>&1 </dev/null';
	const child = spawn("sh", ["-c", script, SERVER_SCRIPT, WEB_URL], {
		detached: true,
		stdio: "ignore",
	});
	child.unref();
}

type ScreenState =
	| { kind: "projects" }
	| { kind: "sessions"; project: ProjectRow }
	| { kind: "session"; project: ProjectRow; session: SessionRow };

class TokenLedgerOverlay {
	private screen: ScreenState = { kind: "projects" };
	private hours = 24;
	private source: SourceFilter;
	private loading = true;
	private error = "";
	private projects: ProjectRow[] = [];
	private sessions: SessionRow[] = [];
	private detail: SessionDetail | null = null;
	private cursor = 0;
	private scroll = 0;
	private seq = 0;

	constructor(
		private readonly tui: { requestRender(): void },
		private readonly theme: Theme,
		private readonly done: (value: void) => void,
		initialSource: SourceFilter,
	) {
		this.source = initialSource;
		void this.load();
	}

	private async load(): Promise<void> {
		const seq = ++this.seq;
		this.loading = true;
		this.error = "";
		this.tui.requestRender();
		try {
			if (this.screen.kind === "projects") {
				const rows = await runUsage<ProjectRow[]>(["projects", String(this.hours), `--source=${this.source}`]);
				if (seq !== this.seq) return;
				this.projects = rows;
				this.cursor = Math.min(this.cursor, Math.max(0, rows.length - 1));
			} else if (this.screen.kind === "sessions") {
				const rows = await runUsage<SessionRow[]>([
					"sessions",
					this.screen.project.key,
					String(this.hours),
					`--source=${this.source}`,
				]);
				if (seq !== this.seq) return;
				this.sessions = rows;
				this.cursor = Math.min(this.cursor, Math.max(0, rows.length - 1));
			} else {
				const d = await runUsage<SessionDetail>(["session", this.screen.session.dir, this.screen.session.id]);
				if (seq !== this.seq) return;
				this.detail = d;
				this.scroll = 0;
			}
			this.loading = false;
		} catch (err) {
			if (seq !== this.seq) return;
			this.loading = false;
			this.error = err instanceof Error ? err.message : String(err);
		}
		this.tui.requestRender();
	}

	handleInput(data: string): void {
		if (matchesKey(data, "escape") || data === "q") {
			this.done();
			return;
		}
		if (data === "w") {
			launchWebDashboard();
			return;
		}
		if (data === "r") {
			void this.load();
			return;
		}
		if (data === "s" && this.screen.kind !== "session") {
			const idx = (SOURCES.indexOf(this.source) + 1) % SOURCES.length;
			this.source = SOURCES[idx];
			this.cursor = 0;
			void this.load();
			return;
		}
		if (this.screen.kind !== "session") {
			const win = WINDOWS.find((w) => w.key === data);
			if (win) {
				this.hours = win.hours;
				this.cursor = 0;
				void this.load();
				return;
			}
		}
		if (data === "b" || matchesKey(data, "backspace") || matchesKey(data, "left")) {
			if (this.screen.kind === "session") {
				this.screen = { kind: "sessions", project: this.screen.project };
				this.cursor = 0;
				void this.load();
			} else if (this.screen.kind === "sessions") {
				this.screen = { kind: "projects" };
				this.cursor = 0;
				void this.load();
			}
			return;
		}
		if (matchesKey(data, "up") || data === "k") {
			if (this.screen.kind === "session") {
				this.scroll = Math.max(0, this.scroll - 1);
			} else {
				this.cursor = Math.max(0, this.cursor - 1);
			}
			this.tui.requestRender();
			return;
		}
		if (matchesKey(data, "down") || data === "j") {
			if (this.screen.kind === "session") {
				this.scroll += 1;
			} else {
				const max = this.screen.kind === "projects" ? this.projects.length - 1 : this.sessions.length - 1;
				this.cursor = Math.min(Math.max(0, max), this.cursor + 1);
			}
			this.tui.requestRender();
			return;
		}
		if (matchesKey(data, "return") || matchesKey(data, "right")) {
			if (this.screen.kind === "projects" && this.projects[this.cursor]) {
				this.screen = { kind: "sessions", project: this.projects[this.cursor] };
				this.cursor = 0;
				void this.load();
			} else if (this.screen.kind === "sessions" && this.sessions[this.cursor]) {
				this.screen = { kind: "session", project: this.screen.project, session: this.sessions[this.cursor] };
				this.scroll = 0;
				void this.load();
			}
		}
	}

	invalidate(): void {}

	render(width: number): string[] {
		const inner = Math.max(40, width - 4);
		const th = this.theme;
		const lines: string[] = [];

		const winText = WINDOWS.map((w) =>
			w.hours === this.hours ? th.fg("accent", `[${w.key}:${w.label}]`) : th.fg("muted", `${w.key}:${w.label}`),
		).join(" ");
		const srcText = th.fg("accent", `source:${this.source}`);
		const title =
			this.screen.kind === "projects"
				? "Token Ledger"
				: this.screen.kind === "sessions"
					? `Token Ledger › ${this.screen.project.name}`
					: `Token Ledger › ${this.screen.project.name} › ${this.screen.session.title || this.screen.session.id}`;

		lines.push(truncateToWidth(th.bold(title), inner));
		if (this.screen.kind !== "session") {
			lines.push(truncateToWidth(`${winText}   ${srcText}`, inner));
		}
		lines.push(th.fg("borderMuted", "─".repeat(inner)));

		if (this.loading) {
			lines.push(th.fg("muted", "Loading transcripts..."));
		} else if (this.error) {
			lines.push(th.fg("error", `Error: ${this.error}`));
		} else if (this.screen.kind === "projects") {
			this.renderProjects(lines, inner);
		} else if (this.screen.kind === "sessions") {
			this.renderSessions(lines, inner);
		} else {
			this.renderDetail(lines, inner);
		}

		lines.push(th.fg("borderMuted", "─".repeat(inner)));
		const help =
			this.screen.kind === "session"
				? "j/k scroll  b back  w open web  r refresh  q close"
				: "j/k select  enter open  1-4 window  s source  w open web  r refresh  q close";
		lines.push(truncateToWidth(th.fg("muted", help), inner));

		const border = th.fg("border", "─".repeat(inner + 2));
		return [
			th.fg("border", "╭") + border + th.fg("border", "╮"),
			...lines.map((l) => th.fg("border", "│ ") + padRight(l, inner) + th.fg("border", " │")),
			th.fg("border", "╰") + border + th.fg("border", "╯"),
		];
	}

	private renderProjects(lines: string[], width: number): void {
		const th = this.theme;
		if (!this.projects.length) {
			lines.push(th.fg("muted", "No sessions in this window."));
			return;
		}
		const totalCost = this.projects.reduce((a, p) => a + p.usage.cost, 0);
		const totalTok = this.projects.reduce((a, p) => a + p.usage.total, 0);
		const totalSessions = this.projects.reduce((a, p) => a + p.sessions, 0);
		lines.push(
			th.fg("accent", fmtCost(totalCost)) +
				th.fg("muted", `  ·  ${fmtTokens(totalTok)} tokens  ·  ${totalSessions} sessions  ·  ${this.projects.length} projects`),
		);
		lines.push("");

		const nameW = Math.max(16, width - 38);
		lines.push(
			th.fg(
				"muted",
				`${padRight("Project", nameW)} ${padLeft("Src", 7)} ${padLeft("Sess", 5)} ${padLeft("Tokens", 8)} ${padLeft("Cost", 9)}`,
			),
		);
		const maxRows = 16;
		const start = Math.max(0, Math.min(this.cursor - Math.floor(maxRows / 2), this.projects.length - maxRows));
		for (let i = start; i < Math.min(this.projects.length, start + maxRows); i++) {
			const p = this.projects[i];
			const src = (p.sources || []).join(",");
			const row = `${padRight(p.name, nameW)} ${padLeft(src, 7)} ${padLeft(String(p.sessions), 5)} ${padLeft(fmtTokens(p.usage.total), 8)} ${padLeft(fmtCost(p.usage.cost), 9)}`;
			lines.push(i === this.cursor ? th.fg("accent", `▸ ${row.slice(0, width - 2)}`) : `  ${row.slice(0, width - 2)}`);
		}
	}

	private renderSessions(lines: string[], width: number): void {
		const th = this.theme;
		if (!this.sessions.length) {
			lines.push(th.fg("muted", "No sessions for this project in this window."));
			return;
		}
		const totalCost = this.sessions.reduce((a, s) => a + s.usage.cost, 0);
		const totalTok = this.sessions.reduce((a, s) => a + s.usage.total, 0);
		lines.push(
			th.fg("accent", fmtCost(totalCost)) +
				th.fg("muted", `  ·  ${fmtTokens(totalTok)} tokens  ·  ${this.sessions.length} sessions`),
		);
		lines.push("");

		const titleW = Math.max(16, width - 48);
		lines.push(
			th.fg(
				"muted",
				`${padRight("Session", titleW)} ${padLeft("Src", 6)} ${padRight("Model", 16)} ${padLeft("Tokens", 8)} ${padLeft("Cost", 9)}`,
			),
		);
		const maxRows = 16;
		const start = Math.max(0, Math.min(this.cursor - Math.floor(maxRows / 2), this.sessions.length - maxRows));
		for (let i = start; i < Math.min(this.sessions.length, start + maxRows); i++) {
			const s = this.sessions[i];
			const model = (s.models[0] || "–").replace(/^claude-/, "");
			const label = s.title || s.id;
			const row = `${padRight(label, titleW)} ${padLeft(s.source || "claude", 6)} ${padRight(model, 16)} ${padLeft(fmtTokens(s.usage.total), 8)} ${padLeft(fmtCost(s.usage.cost), 9)}`;
			lines.push(i === this.cursor ? th.fg("accent", `▸ ${row.slice(0, width - 2)}`) : `  ${row.slice(0, width - 2)}`);
		}
	}

	private renderDetail(lines: string[], width: number): void {
		const th = this.theme;
		const d = this.detail;
		if (!d) return;

		const body: string[] = [];
		body.push(
			th.fg("accent", fmtCost(d.usage.cost)) +
				th.fg(
					"muted",
					`  ·  ${fmtTokens(d.usage.total)} tok (${fmtTokens(d.usage.output)} out)  ·  ${d.usage.requests} reqs  ·  ${fmtDur(Math.max(0, d.end - d.start))}  ·  ${d.calls.length} tools`,
				),
		);
		if (d.cwd) {
			body.push(th.fg("muted", `${d.source || "claude"}  ·  ${d.cwd}  ·  ${fmtAgo(d.end)}`));
		}

		if (d.models.length) {
			body.push("");
			body.push(th.bold("Models"));
			for (const m of d.models.slice(0, 6)) {
				body.push(
					`  ${padRight(m.model.replace(/^claude-/, ""), Math.max(16, width - 28))} ${padLeft(fmtTokens(m.total), 8)} ${padLeft(fmtCost(m.cost), 9)}`,
				);
			}
		}

		if (d.breakdown.length) {
			body.push("");
			body.push(th.bold("Where the cost went"));
			const barW = Math.min(18, Math.max(8, Math.floor(width / 5)));
			for (const b of d.breakdown) {
				const pct = d.usage.cost > 0 ? Math.round((b.cost / d.usage.cost) * 100) : 0;
				body.push(
					`  ${padRight(b.key, 10)} ${th.fg("accent", bar(b.cost, d.usage.cost, barW))} ${padLeft(fmtCost(b.cost), 8)} ${th.fg("muted", `${pct}%`)}`,
				);
			}
		}

		if (d.toolStats.length) {
			body.push("");
			body.push(th.bold("Cost by tool"));
			for (const t of d.toolStats.slice(0, 8)) {
				body.push(
					`  ${padRight(t.tool, Math.max(14, width - 30))} ${padLeft(`${t.n}x`, 6)} ${padLeft(fmtCost(t.cost), 9)}`,
				);
			}
		}

		const viewHeight = 20;
		this.scroll = Math.min(this.scroll, Math.max(0, body.length - viewHeight));
		lines.push(...body.slice(this.scroll, this.scroll + viewHeight));
	}
}

export default function tokenLedgerExtension(pi: ExtensionAPI) {
	pi.registerCommand("tokens", {
		description: "Token and cost ledger across Pi and Claude Code (use '/tokens web' for browser dashboard)",
		handler: async (args: string, ctx: ExtensionCommandContext) => {
			if (!existsSync(USAGE_SCRIPT)) {
				ctx.ui.notify(`token-ledger not found at ${LEDGER_ROOT}`, "error");
				return;
			}
			const trimmed = args.trim().toLowerCase();
			if (trimmed === "web") {
				launchWebDashboard();
				ctx.ui.notify(`Token ledger web dashboard: ${WEB_URL}`, "info");
				return;
			}
			const initialSource: SourceFilter =
				trimmed === "pi" || trimmed === "claude" || trimmed === "all" ? trimmed : "all";
			if (ctx.mode !== "tui") {
				const rows = await runUsage<ProjectRow[]>(["projects", "24", `--source=${initialSource}`]);
				const total = rows.reduce((a, p) => a + p.usage.cost, 0);
				ctx.ui.notify(`24h (${initialSource}): ${fmtCost(total)} across ${rows.length} projects`, "info");
				return;
			}
			await ctx.ui.custom<void>(
				(tui, theme, _keybindings, done) => new TokenLedgerOverlay(tui, theme, done, initialSource),
				{
					overlay: true,
					overlayOptions: { anchor: "center", width: "86%", maxHeight: "86%" },
				},
			);
		},
	});
}
