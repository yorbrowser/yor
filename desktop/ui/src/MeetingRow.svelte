<!-- [MeetingRowView] Live Calendar's Show Next Meeting Link: the meeting as a row under the favorites, over the space's name, with Join at its end (#3093). -->
<script lang="ts">
  import type { Command, ShellState } from "./host";
  import { tip } from "./hangs";
  import { t } from "./l10n";
  import { moves } from "./motion";
  import SpaceIcon from "./SpaceIcon.svelte";
  let { meeting, dark, send }: { meeting: NonNullable<ShellState["meeting"]>; /** The space's theme is. */ dark: boolean; send: (c: Command) => void } = $props();
  const does = (title: "open" | "join" | "dismiss") => () => send({ do: "meeting", title });
  const comes = (_: Element) => ({ duration: moves() ? 150 : 0, css: (n: number) => `opacity: ${n}` });
</script>

<div class="meeting" data-meeting in:comes|global style:--join={dark ? "var(--badge)" : "var(--folderTint)"} {@attach tip(() => ({ text: meeting.time, at: "pointer" }))}>
  <button class="open" aria-label={meeting.title} onclick={does("open")}></button>
  <span class="glyph" aria-hidden="true">{#if meeting.emoji}{meeting.emoji}{:else}<SpaceIcon icon={{ emoji: "", symbol: "video" }} size={13} />{/if}</span>
  <span class="title">{meeting.title}</span>
  <button class="dismiss" aria-label={t("Dismiss")} onclick={does("dismiss")}><svg width="10" height="10" viewBox="0 0 10 10" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="m1.500 1.500 7 7M8.500 1.500l-7 7" /></svg></button>
  <button class="join" onclick={does("join")}>{t("Join")}</button>
</div>

<style>
  .meeting { position: relative; display: flex; flex: none; align-items: center; height: var(--rowHeight); margin-bottom: var(--rowSpacing); padding-left: var(--rowLeading); box-sizing: border-box; }
  .meeting::before { content: ""; position: absolute; inset: var(--rowFillInset) 0; border-radius: var(--rowFillCorner, 10px); }
  .meeting:hover::before { background: var(--hover); }
  .open { position: absolute; inset: 0; border-radius: var(--rowFillCorner, 10px); }
  .glyph, .title { position: relative; pointer-events: none; }
  .glyph { display: grid; place-items: center; flex: none; width: var(--favicon); margin-right: var(--tabTitleGap); font-size: 14px; color: var(--folderTint); }
  .title { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .dismiss { position: relative; display: none; place-items: center; flex: none; width: 20px; height: 20px; margin-right: 4px; color: var(--secondary); }
  .meeting:hover .dismiss, .dismiss:focus-visible { display: grid; }
  .join { position: relative; flex: none; min-width: 44px; height: 22px; margin-left: 4px; padding: 0 8px; border-radius: round(5 * var(--cornerUnit), 1px); font-size: 13px; font-weight: 600; text-align: center; color: #fff; background: var(--join); }
  .meeting:hover .join { margin-right: calc((var(--rowHeight) - 2 * var(--rowFillInset) - 22px) / 2); }
  .join:active { background: color-mix(in srgb, #000 15%, var(--join)); }
</style>
