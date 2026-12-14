/**
 * Copies text in the FiveM CEF (Chromium 144). The resource frame has no Clipboard API, so a read-only textarea is
 * focused and selected and `execCommand("copy")` runs; that works only while the page has focus during a real click
 * or key press (a copy started by a Lua message is refused). Returns whether the browser reported the copy.
 */
export function copyText(text: string): boolean {
  const previous = document.activeElement;
  const box = document.createElement("textarea");
  box.value = text;
  box.readOnly = true;
  box.style.cssText = "position:fixed;top:0;left:0;opacity:0;pointer-events:none";
  document.body.appendChild(box);
  box.focus({ preventScroll: true });
  box.select();
  let copied = false;
  try {
    copied = document.execCommand("copy");
  } catch {
    copied = false;
  }
  box.remove();
  if (previous instanceof HTMLElement) previous.focus({ preventScroll: true });
  return copied;
}
