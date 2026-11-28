import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

export default function (pi: ExtensionAPI) {
    pi.on("tool_call", async (event, ctx) => {
        const dangerous_command = event.toolName === "bash" && (event.input.command as string).includes("rm -rf");
        if (dangerous_command) {
            const ok = await ctx.ui.confirm("Dangerous!", "Allow rm -rf?");
            if (!ok) return { block: true, reason: "blocked by user" };
        }
    });
}
