import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// Auto-allow only a plain `rm -rf /tmp/<path>...` with no chaining, globs, vars, or `.`/`..` segments.
export function isTmpOnlyRm(command: string): boolean {
    const m = command.trim().match(/^rm -rf((?: +\/tmp\/[A-Za-z0-9._\/-]+)+)$/);
    if (!m) return false;
    return m[1].trim().split(/ +/).every((p) => {
        const segs = p.split("/").slice(2);
        return segs[0] !== "" && segs.every((s) => s !== "." && s !== "..");
    });
}

export default function (pi: ExtensionAPI) {
    pi.on("tool_call", async (event, ctx) => {
        if (event.toolName !== "bash") return;
        const command = event.input.command as string;
        if (command.includes("rm -rf") && !isTmpOnlyRm(command)) {
            const ok = await ctx.ui.confirm("Dangerous!", "Allow rm -rf?");
            if (!ok) return { block: true, reason: "blocked by user" };
        }
    });
}
