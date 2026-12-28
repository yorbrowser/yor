<!-- Settings ▸ Command bar ▸ Excluded sites ▸ Manage… (CommandBarExcludedSitesView.swift, 460 wide, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import type { Command, ExcludedSitesState } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { list, send }: { list: ExcludedSitesState; send: (c: Command) => void } = $props();
  let editing = $state<string>();
  let input = $state("");
  /** Another one begun takes the problem away until the next save. */
  let quiet = $state(false);
  let field = $state<HTMLInputElement>();
  const close = () => send({ do: "excludedSites", title: "close" });
  function edit(site?: string) {
    [editing, input, quiet] = [site, site ?? "", true];
    field?.focus();
  }
  function save() {
    quiet = false;
    send({ do: "excludedSites", title: "save", url: input, ...(editing === undefined ? {} : { name: editing }) });
  }
  let taken = untrack(() => list.taken);
  $effect(() => { if (list.taken !== taken) { taken = list.taken; untrack(() => edit()); } });
  const focus = (node: HTMLElement): void => { node.focus(); };
  const ready = $derived(input.trim() !== "");
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }} />

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Excluded sites")}><form onsubmit={(e) => { e.preventDefault(); if (ready) save(); }}>
    <header><span><b>{t("Excluded sites")}</b><small>{t("Sites and their subdomains stay in your history and can still be opened.")}</small></span>
      <button type="button" class="close" aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="13" height="13" viewBox="0 0 13 13" stroke="currentColor" stroke-width="1" stroke-linecap="round" aria-hidden="true"><path d="m1.500 1.500 10 10M11.500 1.500l-10 10" /></svg></button></header>
    <div class="line">
      <input bind:this={field} {@attach focus} bind:value={input} aria-label={t("Domain or URL")} placeholder={t("Domain or URL")} spellcheck="false" autocomplete="off" />
      {#if editing !== undefined}<button type="button" class="push" onclick={() => edit()}>{t("Cancel")}</button>{/if}
      <button class="push main" disabled={!ready}>{editing === undefined ? t("Add") : t("Save")}</button>
    </div>
    {#if list.problem && !quiet}<p class="problem" role="alert">{list.problem}</p>{/if}
    <hr />
    <div class="rows">
      {#each list.sites as site (site)}
        <div class="row"><i title={site}>{site}</i>
          <button type="button" aria-label={t("Edit %@", site)} title={t("Edit")} onclick={() => edit(site)}><svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" aria-hidden="true"><path d="m2 12 .7-3L9.5 2.2a1.2 1.2 0 0 1 1.7 0l.6.6a1.2 1.2 0 0 1 0 1.7L5 11.3Z" /></svg></button>
          <button type="button" aria-label={t("Remove %@", site)} title={t("Remove")} onclick={() => { send({ do: "excludedSites", title: "remove", name: site }); if (editing === site) edit(); }}><svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.5" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.4" stroke-linecap="round" /></svg></button></div>
      {:else}<p class="none">{t("No excluded sites.")}</p>{/each}
    </div>
  </form></div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  form { display: flex; flex-direction: column; gap: 12px; }
  .sheet { box-sizing: border-box; width: min(460px, 100% - 32px); max-height: calc(100% - 32px); overflow-y: auto; padding: 24px; border-radius: 10px; font-size: 13px; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header, .line, .row { display: flex; align-items: center; gap: 8px; }
  span { flex: 1; min-width: 0; }
  header b { display: block; margin-bottom: 2px; }
  small { font-size: 11px; color: var(--dim); }
  input { box-sizing: border-box; flex: 1; min-width: 0; height: 24px; padding: 0 6px; border: 0; border-radius: 5.5px; outline: 0; color: inherit; font: 13px var(--font); user-select: text; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  input:focus { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 50%, transparent); }
  .push { height: 24px; padding: 0 12px; border-radius: 6px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  .main { color: #fff; background: var(--accent); }
  .main:disabled { opacity: 0.45; }
  .close { display: grid; place-items: center; width: 32px; height: 32px; color: var(--dim); }
  .problem { margin: 0; font-size: 11px; color: var(--dim); }
  hr { width: 100%; margin: 0; border: 0; border-top: 1px solid var(--line); }
  .rows { flex: none; height: 156px; overflow-y: auto; scrollbar-width: thin; padding: 0 4px; }
  .row + .row { margin-top: 12px; }
  .row i { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-style: normal; }
  .row button { display: grid; place-items: center; width: 18px; height: 18px; }
  .none { display: grid; place-content: center; height: 100%; margin: 0; font-size: 11px; text-align: center; color: var(--dim); }
</style>
