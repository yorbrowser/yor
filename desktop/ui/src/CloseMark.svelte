<script lang="ts">
  // [SidebarGlyphButton.setCloseMark] Arc's own strokes, not a symbol: 2 pt, round, 4.25 pt each way.
  // `split`: Arc's separate button, and its arrow the other way, which puts a tab beside the open one [SidebarSymbols.splitMark].
  let { minus = false, split }: { minus?: boolean; split?: "join" | "separate" } = $props();
</script>

{#if split}<svg width="24" height="24" viewBox="-12 -12 24 24" fill="none" stroke="currentColor" aria-hidden="true" data-mark={split}><path stroke-width="1.500" d="M-7.750-5.500v.050a1.300 1.300 0 0 1 1.300-1.300h12.900a1.300 1.300 0 0 1 1.300 1.300v10.900a1.300 1.300 0 0 1-1.300 1.300h-12.900a1.300 1.300 0 0 1-1.300-1.300v.050M.250-6v12" /><path stroke-width="2" d={split === "join" ? "M-9-3h5v5M-9 2l5-5" : "M-9-3v5h5M-9 2l5-5"} /></svg>{:else}<svg width="24" height="24" viewBox="-12 -12 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d={minus ? "M-4.25 0H4.25" : "M-4.25-4.25 4.25 4.25M4.25-4.25-4.25 4.25"} /></svg>{/if}
