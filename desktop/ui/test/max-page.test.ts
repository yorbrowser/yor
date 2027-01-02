import { readFileSync } from "node:fs";
import { beforeEach, describe, expect, it } from "vitest";

const source = readFileSync("/Packages/CraCore/Sources/CraCore/DesktopMax.swift", "utf8");
const script = source.split('sensitiveFieldsScript = #"""\n')[1]!.split('"""#')[0]!;
const says = () => (0, eval)(script) as string;

describe("Max reads no page with a field for a secret [DesktopMax.sensitiveFieldsScript]", () => {
  beforeEach(() => { document.body.innerHTML = ""; });
  it.each([
    "<input type=password>", "<div hidden><input type='password'></div>", "<input autocomplete='section-a cc-number'>", "<input autocomplete=one-time-code>",
    "<input name=card_number>", "<input id='cvv'>", "<input type=text name=motdepasse>",
  ])("%s", (html) => { document.body.innerHTML = html; expect(says()).toBe("sensitive"); });
  it("nor one where it is in a component's own tree", () => {
    const outer = document.createElement("x-login"), inner = document.createElement("x-field");
    outer.attachShadow({ mode: "open" }).append(inner);
    inner.attachShadow({ mode: "open" }).innerHTML = "<input type=password>";
    document.body.append(outer);
    expect(says()).toBe("sensitive");
  });
  it("any other is read", () => {
    document.body.innerHTML = "<input name=q><input type=email autocomplete=email><input type=hidden name=password><textarea></textarea><p>password</p>";
    expect(says()).toBe("plain");
  });
});
