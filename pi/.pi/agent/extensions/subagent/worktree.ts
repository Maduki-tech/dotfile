/**
 * Git worktree helpers for isolated subagent execution.
 */

import { execFile } from "node:child_process";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { promisify } from "node:util";

const execFileAsync = promisify(execFile);

export interface WorktreeInfo {
	repoRoot: string;
	worktreePath: string;
	branch: string;
	baseRef: string;
}

async function runGit(cwd: string, args: string[]): Promise<string> {
	const { stdout } = await execFileAsync("git", args, { cwd, maxBuffer: 4 * 1024 * 1024 });
	return stdout.trim();
}

function sanitizeSlug(input: string): string {
	return input
		.toLowerCase()
		.replace(/[^a-z0-9._-]+/g, "-")
		.replace(/^-+|-+$/g, "")
		.slice(0, 40);
}

export async function createSubagentWorktree(
	cwd: string,
	taskId: string,
	options?: { baseBranch?: string; label?: string },
): Promise<WorktreeInfo> {
	const repoRoot = await runGit(cwd, ["rev-parse", "--show-toplevel"]);
	const repoName = sanitizeSlug(path.basename(repoRoot)) || "repo";
	const labelSlug = options?.label ? sanitizeSlug(options.label) : "";
	const slug = labelSlug ? `${taskId}-${labelSlug}` : taskId;

	const baseRef = options?.baseBranch?.trim() || "HEAD";
	const branch = `pi-subagent/${slug}`;

	const baseDir = path.join(os.tmpdir(), "pi-subagent-worktrees", repoName);
	await fs.promises.mkdir(baseDir, { recursive: true });
	const worktreePath = path.join(baseDir, slug);

	await runGit(repoRoot, ["worktree", "add", "-b", branch, worktreePath, baseRef]);

	return {
		repoRoot,
		worktreePath,
		branch,
		baseRef,
	};
}

export async function removeSubagentWorktree(info: WorktreeInfo): Promise<void> {
	try {
		await runGit(info.repoRoot, ["worktree", "remove", "--force", info.worktreePath]);
	} catch {
		// Fall back to removing the directory and pruning stale worktree metadata.
		await fs.promises.rm(info.worktreePath, { recursive: true, force: true });
		await runGit(info.repoRoot, ["worktree", "prune"]).catch(() => undefined);
	}
}
