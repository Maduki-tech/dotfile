import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { isAbsolute, relative, resolve, sep } from "node:path";

function sanitizeStatusText(text: string): string {
	return text
		.replace(/[\r\n\t]/g, " ")
		.replace(/ +/g, " ")
		.trim();
}

function formatTokens(count: number): string {
	if (count < 1000) return count.toString();
	if (count < 10_000) return `${(count / 1000).toFixed(1)}k`;
	if (count < 1_000_000) return `${Math.round(count / 1000)}k`;
	if (count < 10_000_000) return `${(count / 1_000_000).toFixed(1)}M`;
	return `${Math.round(count / 1_000_000)}M`;
}

function formatCwd(cwd: string, home: string | undefined): string {
	if (!home) return cwd;
	const resolvedCwd = resolve(cwd);
	const resolvedHome = resolve(home);
	const rel = relative(resolvedHome, resolvedCwd);
	const insideHome = rel === "" || (rel !== ".." && !rel.startsWith(`..${sep}`) && !isAbsolute(rel));
	if (!insideHome) return cwd;
	return rel === "" ? "~" : `~${sep}${rel}`;
}

export default function (pi: ExtensionAPI) {
	let enabled = true;

	const applyFooter = (ctx: ExtensionContext) => {
		if (ctx.mode !== "tui") return;

		if (!enabled) {
			ctx.ui.setFooter(undefined);
			return;
		}

		ctx.ui.setFooter((tui, theme, footerData) => {
			const unsub = footerData.onBranchChange(() => tui.requestRender());

			return {
				dispose: unsub,
				invalidate() {},
				render(width: number): string[] {
					const home = process.env.HOME || process.env.USERPROFILE;
					let pwd = formatCwd(ctx.sessionManager.getCwd(), home);

					const branch = footerData.getGitBranch();
					if (branch) pwd = `${pwd} (${branch})`;

					const sessionName = ctx.sessionManager.getSessionName();
					if (sessionName) pwd = `${pwd} • ${sessionName}`;

					const usage = ctx.getContextUsage();
					const contextWindow = usage?.contextWindow ?? ctx.model?.contextWindow ?? 0;
					const usedTokens = usage?.tokens ?? null;
					const percentValue =
						usage?.percent ??
						(usedTokens !== null && contextWindow > 0 ? (usedTokens / contextWindow) * 100 : null);

					const windowStr = contextWindow > 0 ? formatTokens(contextWindow) : "?";
					const contextText =
						percentValue !== null && usedTokens !== null
							? `${percentValue.toFixed(1)}% (${formatTokens(usedTokens)}/${windowStr})`
							: `? (?/${windowStr})`;

					let statsLeft: string;
					if (percentValue !== null && percentValue > 90) {
						statsLeft = theme.fg("error", contextText);
					} else if (percentValue !== null && percentValue > 70) {
						statsLeft = theme.fg("warning", contextText);
					} else {
						statsLeft = theme.fg("dim", contextText);
					}

					let statsLeftWidth = visibleWidth(statsLeft);
					if (statsLeftWidth > width) {
						statsLeft = truncateToWidth(statsLeft, width, theme.fg("dim", "..."));
						statsLeftWidth = visibleWidth(statsLeft);
					}

					const minPadding = 2;
					const modelName = ctx.model?.id || "no-model";
					let rightBase = modelName;
					if (ctx.model?.reasoning) {
						const thinkingLevel = pi.getThinkingLevel() || "off";
						rightBase =
							thinkingLevel === "off"
								? `${modelName} • thinking off`
								: `${modelName} • ${thinkingLevel}`;
					}

					let rightSide = rightBase;
					if (footerData.getAvailableProviderCount() > 1 && ctx.model) {
						const withProvider = `(${ctx.model.provider}) ${rightBase}`;
						if (statsLeftWidth + minPadding + visibleWidth(withProvider) <= width) {
							rightSide = withProvider;
						}
					}

					const rightWidth = visibleWidth(rightSide);
					let statsLine: string;
					if (statsLeftWidth + minPadding + rightWidth <= width) {
						const pad = " ".repeat(width - statsLeftWidth - rightWidth);
						statsLine = statsLeft + theme.fg("dim", pad + rightSide);
					} else {
						const availableForRight = width - statsLeftWidth - minPadding;
						if (availableForRight > 0) {
							const truncatedRight = truncateToWidth(rightSide, availableForRight, "");
							const pad = " ".repeat(Math.max(0, width - statsLeftWidth - visibleWidth(truncatedRight)));
							statsLine = statsLeft + theme.fg("dim", pad + truncatedRight);
						} else {
							statsLine = statsLeft;
						}
					}

					const pwdLine = truncateToWidth(theme.fg("dim", pwd), width, theme.fg("dim", "..."));
					const lines = [pwdLine, statsLine];

					const statuses = footerData.getExtensionStatuses();
					if (statuses.size > 0) {
						const statusLine = Array.from(statuses.entries())
							.sort(([a], [b]) => a.localeCompare(b))
							.map(([, text]) => sanitizeStatusText(text))
							.join(" ");
						lines.push(truncateToWidth(statusLine, width, theme.fg("dim", "...")));
					}

					return lines;
				},
			};
		});
	};

	pi.on("session_start", (_event, ctx) => {
		applyFooter(ctx);
	});

	pi.registerCommand("footer", {
		description: "Toggle minimal context footer",
		handler: async (_args, ctx) => {
			enabled = !enabled;
			applyFooter(ctx);
			ctx.ui.notify(enabled ? "Minimal footer enabled" : "Default footer restored", "info");
		},
	});
}
