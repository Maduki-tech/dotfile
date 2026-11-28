import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

const STATUS_KEY = "git-status";

function parseShortstat(text: string) {
	return {
		added: Number(text.match(/(\d+) insertion/)?.[1] ?? 0),
		removed: Number(text.match(/(\d+) deletion/)?.[1] ?? 0),
	};
}

export default function (pi: ExtensionAPI) {
	let timer: ReturnType<typeof setInterval> | undefined;
	let refreshing = false;

	const refresh = async (ctx: ExtensionContext) => {
		if (refreshing || !ctx.hasUI) return;
		refreshing = true;

		try {
			const status = await pi.exec("git", ["status", "--short", "--branch"], {
				cwd: ctx.cwd,
				timeout: 2_000,
			});

			if (status.code !== 0) {
				ctx.ui.setStatus(STATUS_KEY, undefined);
				return;
			}

			const [branchLine = "", ...files] = status.stdout.trimEnd().split("\n");
			const branch = branchLine.replace(/^##\s*/, "") || "detached";
			const changes = files.filter(Boolean);
			const untracked = changes.filter((line) => line.startsWith("??")).length;
			const stat = await pi.exec("git", ["diff", "HEAD", "--shortstat"], {
				cwd: ctx.cwd,
				timeout: 2_000,
			});
			const { added, removed } = parseShortstat(stat.stdout);
			const theme = ctx.ui.theme;
			const parts = [theme.fg("accent", ` ${branch}`)];

			if (added) parts.push(theme.fg("success", `+${added}`));
			if (removed) parts.push(theme.fg("error", `-${removed}`));
			if (untracked) parts.push(theme.fg("warning", `?${untracked}`));
			if (!added && !removed && !untracked) parts.push(theme.fg("dim", "clean"));

			ctx.ui.setStatus(STATUS_KEY, parts.join(" "));
		} catch {
			ctx.ui.setStatus(STATUS_KEY, undefined);
		} finally {
			refreshing = false;
		}
	};

	pi.on("session_start", async (_event, ctx) => {
		if (timer) clearInterval(timer);
		await refresh(ctx);
		timer = setInterval(() => void refresh(ctx), 2_000);
	});

	pi.on("tool_execution_end", async (_event, ctx) => {
		await refresh(ctx);
	});

	pi.on("user_bash", async (_event, ctx) => {
		await refresh(ctx);
	});

	pi.on("session_shutdown", async (_event, ctx) => {
		if (timer) clearInterval(timer);
		timer = undefined;
		ctx.ui.setStatus(STATUS_KEY, undefined);
	});
}
