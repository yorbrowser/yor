<!-- Settings ▸ AI ▸ Max: the person's own key or local model, what Max does with it, and what was used. -->
<script lang="ts">
  import { untrack, type Snippet } from "svelte";
  import SettingsBand from "./SettingsBand.svelte";
  import type { Command, MaxSettings } from "./host";
  import { t } from "./l10n";

  let { max, send, cards }: { max: MaxSettings; send: (c: Command) => void; cards: Snippet } = $props();
  const act = (title: string, more: { name?: string; text?: string; url?: string; on?: boolean } = {}) => send({ do: "max", title: `set ${title}`, ...more });
  let who = $state(untrack(() => max.provider ?? max.providers[0]?.id ?? "")), typed = $state(""), address = $state(untrack(() => max.local[0]?.value ?? "")), site = $state("");
  const chosen = $derived(max.providers.find((p) => p.id === who));
  /** The key leaves the field as it is tried: it stays nowhere in the interface. */
  function connect() {
    if (!chosen || max.connecting) return;
    act("connect", { name: chosen.id, text: typed, ...(chosen.key ? {} : { url: address }) });
    typed = "";
  }
  function exclude() { if (site.trim()) act("exclude", { text: site }); site = ""; }
</script>

<div class="body">
  <SettingsBand name="max" />
  <p class="blurb">{t("Ask about a page, tidy tabs, name downloads and more, with the AI model you choose. You bring your own key, or a model on your computer, and requests go straight there.")}</p>
  <section class={["status", { on: max.on }]}>
    <div>
      <h2>{max.title}</h2><p>{max.line}</p>
      {#if max.key}<p class="key">{max.name} · {max.key}</p>{/if}
      {#if max.connected && max.note && max.note !== chosen?.note}<p class="key">{max.note}</p>{/if}
    </div>
    {#if max.connected}<button class="plain" onclick={() => act("disconnect")}>{max.key ? t("Remove Key") : t("Disconnect")}</button>
      <input type="checkbox" role="switch" aria-label={t("Use Max")} checked={max.on} onchange={(e) => act("on", { on: e.currentTarget.checked })} />{/if}
  </section>

  <h3>{max.connected ? t("Change the key or the provider") : t("Add your key")}</h3>
  <section class="card">
    <div class="tiles" role="radiogroup" aria-label={t("Provider")}>{#each max.providers as p (p.id)}<button role="radio" aria-checked={who === p.id} onclick={() => (who = p.id)}>{p.name}</button>{/each}</div>
    {#if chosen}
      <form onsubmit={(e) => { e.preventDefault(); connect(); }}>
        {#if !chosen.key}<input class="field" list="max-local" bind:value={address} aria-label={t("Address")} spellcheck="false" autocomplete="off" />
          <datalist id="max-local">{#each max.local as l (l.value)}<option value={l.value}>{l.title}</option>{/each}</datalist>{/if}
        <input class="field" type="password" bind:value={typed} placeholder={chosen.key ? t("Paste your key") : t("Key, if it needs one")} aria-label={chosen.key ? t("Paste your key") : t("Key, if it needs one")} spellcheck="false" autocomplete="off" />
        <button class="plain" disabled={max.connecting || (chosen.key ? !typed.trim() : !address.trim())}>{max.connecting ? t("Checking…") : t("Connect")}</button>
      </form>
      <p class="about">{chosen.note} {#if chosen.page}<button class="link" onclick={() => act("keyPage", { name: chosen.id })}>{t("Get a key")}</button>{/if}</p>
    {/if}
    {#if max.notice}<p class={["said", { failed: max.failed }]} role={max.failed ? "alert" : "status"}>{max.notice}</p>{/if}
  </section>

  {@render cards()}

  {#if max.connected || max.uses.length}
    <h3>{t("Used this month")}</h3>
    <section class="card"><div class="row"><span>{max.spent}</span>{#if max.uses.length}<button class="plain" onclick={() => act("clearUses")}>{t("Clear")}</button>{/if}</div>
      {#if max.uses.length}<details><summary>{t("Details")}</summary>{#each max.uses as use, i (i)}<div class="row"><span><b>{use.title}</b><small>{use.model}</small></span><small>{use.detail}</small></div>{/each}</details>{/if}</section>
  {/if}

  <h3>{t("Sites Max never reads")}</h3>
  <section class="card">
    {#each max.excluded as name (name)}<div class="row"><span>{name}</span><button class="plain" aria-label="{t("Remove")} {name}" onclick={() => act("include", { text: name })}>{t("Remove")}</button></div>{/each}
    <form onsubmit={(e) => { e.preventDefault(); exclude(); }}><input class="field" bind:value={site} placeholder={t("example.com")} aria-label={t("Add a site")} spellcheck="false" autocomplete="off" /><button class="plain" disabled={!site.trim()}>{t("Add")}</button></form>
  </section>
</div>

<style>
  .body { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; overflow-y: auto; scrollbar-width: thin; scrollbar-gutter: stable both-edges; padding: 20px 54px; }
  p { margin: 0; font-size: 12px; color: var(--dim); }
  h2 { margin: 0 0 3px; font-size: 17px; font-weight: 600; }
  h3 { margin: 20px 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .blurb { margin: 0 10px 16px; font-size: 13px; color: inherit; }
  .status { display: flex; align-items: center; gap: 12px; padding: 16px; border-radius: 12px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .status.on { background: light-dark(rgb(52 199 89 / 0.06), rgb(48 209 88 / 0.06)); box-shadow: inset 0 0 0 1px rgb(52 199 89 / 0.35); }
  .status > div { flex: 1; min-width: 0; }
  .key { margin-top: 5px; font-size: 11px; }
  .card { margin-bottom: 20px; padding: 0 10px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .tiles { display: flex; flex-wrap: wrap; gap: 8px; padding-top: 10px; }
  .tiles button { flex: 1; min-width: 84px; height: 40px; padding: 0 8px; border-radius: 9px; font-size: 12.5px; font-weight: 600; background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.04)); box-shadow: inset 0 0 0 1px light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); }
  .tiles [aria-checked=true] { box-shadow: inset 0 0 0 1.5px var(--accent); }
  form { display: flex; gap: 8px; padding: 10px 0; }
  .field { flex: 1; min-width: 0; height: 24px; box-sizing: border-box; padding: 0 8px; border: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: 0 0 0 0.5px var(--line); }
  .about, .said { padding-bottom: 10px; font-size: 11px; user-select: text; }
  .failed { color: light-dark(#d70015, #ff453a); }
  .link { display: inline; padding: 0; font: inherit; color: var(--accent); text-decoration: underline; }
  .row { display: flex; align-items: center; gap: 8px; min-height: 34px; padding-block: 5px; }
  .row + .row, .row + form { border-top: 1px solid var(--line); }
  .row > span { flex: 1; min-width: 0; overflow-wrap: anywhere; }
  .row b { display: block; font-weight: 400; }
  small { font-size: 11px; color: var(--dim); }
  details { padding-bottom: 8px; }
  summary { font-size: 11px; color: var(--dim); }
  .plain { flex: none; height: 24px; padding: 0 10px; border-radius: 5.5px; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
  .plain:disabled { opacity: 0.45; }
  button:focus-visible, .field:focus-visible { outline: 2px solid var(--accent); }
  [role=switch] { appearance: none; position: relative; flex: none; width: 38px; height: 22px; margin: 0; border-radius: 11px; background: light-dark(rgb(0 0 0 / 0.16), rgb(255 255 255 / 0.2)); transition: background 0.15s; }
  [role=switch]::after { content: ""; position: absolute; left: 1px; top: 1px; width: 20px; height: 20px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgb(0 0 0 / 0.25); transition: translate 0.15s; }
  [role=switch]:checked { background: var(--accent); }
  [role=switch]:checked::after { translate: 16px 0; }
</style>
