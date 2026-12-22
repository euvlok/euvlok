// @description Force Atkinson Hyperlegible Next and Berkeley Maple NF (falling back to Maple Mono NF CN)
// @version 1.0.0
// @platform desktop

if (phoenix.fonts?.supported()) {
  const installed = new Set(phoenix.fonts.list());
  const pick = (candidates) =>
    installed.size > 0
      ? (candidates.find((name) => installed.has(name)) ?? "")
      : candidates[0];

  const main = pick(["Atkinson Hyperlegible Next"]);
  const mono = pick(["Berkeley Maple NF", "Maple Mono NF CN"]);

  if (main || mono) {
    phoenix.fonts.set({ main, mono });
  }
}
