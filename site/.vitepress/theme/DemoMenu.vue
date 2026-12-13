<script setup lang="ts">
import { nextTick, onBeforeUnmount, ref, useId } from "vue";
import { withBase } from "vitepress";

/**
 * The hero's live demo button: a disclosure that lists the demos, the same choices
 * and names as the nav's "Live demos" menu (site/.vitepress/config.mts). Closes on
 * Escape, a click outside, or focus moving out of it.
 */

const demos = [
  { text: "Website", link: withBase("/demo/") },
  { text: "Android app", link: withBase("/demo-android/") },
  { text: "iOS app", link: withBase("/demo-ios/") },
  { text: "macOS app", link: withBase("/demo-macos/") },
];

const id = useId();
const open = ref(false);
const root = ref<HTMLElement>();
const button = ref<HTMLButtonElement>();

function onPointerDown(e: PointerEvent) {
  if (!root.value?.contains(e.target as Node)) close();
}

function toggle() {
  if (open.value) {
    close();
    return;
  }
  open.value = true;
  document.addEventListener("pointerdown", onPointerDown);
}

function close(refocus = false) {
  open.value = false;
  document.removeEventListener("pointerdown", onPointerDown);
  if (refocus) void nextTick(() => button.value?.focus());
}

function onFocusOut(e: FocusEvent) {
  if (open.value && !root.value?.contains(e.relatedTarget as Node)) close();
}

onBeforeUnmount(() => document.removeEventListener("pointerdown", onPointerDown));
</script>

<template>
  <div ref="root" class="dm" @keydown.esc="close(true)" @focusout="onFocusOut">
    <button
      ref="button"
      type="button"
      class="dm-button"
      :aria-expanded="open"
      :aria-controls="id"
      @click="toggle"
    >
      See a live demo
      <svg viewBox="0 0 24 24" aria-hidden="true" :class="{ 'dm-up': open }">
        <path d="M7 10l5 5 5-5" />
      </svg>
    </button>
    <ul v-show="open" :id="id" class="dm-list">
      <li v-for="d in demos" :key="d.link">
        <a :href="d.link" target="_blank" rel="noopener" @click="close()">{{ d.text }}</a>
      </li>
    </ul>
  </div>
</template>

<style scoped>
.dm {
  position: relative;
}
/* The hero's ghost button (Home.vue's .vh-btn-ghost), with a chevron */
.dm-button {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  min-height: 46px;
  padding: 0 18px 0 22px;
  border: 1px solid var(--vc-line-strong);
  border-radius: 999px;
  background: none;
  color: var(--vp-c-text-1);
  font-family: inherit;
  font-size: 15px;
  font-weight: 600;
  cursor: pointer;
  transition: border-color 0.15s;
}
.dm-button:hover,
.dm-button[aria-expanded="true"] {
  border-color: var(--vp-c-text-1);
}
.dm-button svg {
  width: 16px;
  height: 16px;
  fill: none;
  stroke: currentColor;
  stroke-width: 2;
  stroke-linecap: round;
  stroke-linejoin: round;
  transition: transform 0.15s;
}
.dm-button svg.dm-up {
  transform: rotate(180deg);
}
/* Like the nav's flyout menus */
.dm-list {
  position: absolute;
  top: calc(100% + 8px);
  left: 0;
  z-index: 10;
  min-width: 200px;
  margin: 0;
  padding: 6px;
  list-style: none;
  background: var(--vp-c-bg-elv);
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  box-shadow: var(--vp-shadow-3);
}
.dm-list li {
  margin: 0;
}
.dm-list a {
  display: block;
  padding: 8px 12px;
  border-radius: 6px;
  font-size: 14px;
  font-weight: 500;
  line-height: 20px;
  color: var(--vp-c-text-1);
  text-decoration: none;
  white-space: nowrap;
}
.dm-list a:hover,
.dm-list a:focus-visible {
  background: var(--vp-c-default-soft);
  color: var(--vp-c-brand-1);
}
@media (prefers-reduced-motion: reduce) {
  .dm-button svg {
    transition: none;
  }
}
</style>
