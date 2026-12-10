# Collider Master Design & Architecture Specification (Repeatable Spec)

> **Purpose:** Permanent, repeatable source of truth capturing all explicit architectural, visual, behavioral, and copy rules stated by the user — including verbatim review comments, Home / Voting / Columns mechanics, `Conversations` design, Theme Gallery & Premium Market standards, Media & Video streaming rules, Figma parity requirements, Configuration/Agent mappings, and Presentation standards.

---

## 1. Foundational Philosophy & Invariants

1. **Mobile-First Spatial Experience (`9:16` Portrait Primary):**
   - Collider is a mobile app (`9:16` portrait phone frame; `DevicePreview` on web presents an iPhone 16 Pro mobile shell without offering alternate desktop layouts).
   - **No Edge-to-Edge Windows:** Floating spatial panels (`Conversations`, `Discover`, `Files`, `Documents`, `Browser`, `Home Wrapper`) maintain generous spatial margins on all sides so the living wallpaper background breathes around every pane. Never pin chrome awkwardly flush to screen corners (`left: 0, top: 0`) or stretch overlays edge-to-edge.
   - **No Pushing UI Panels with Expansion:** Overlays float independently above the background and compose cleanly without pushing, colliding with, shrinking, or shifting unrelated panels or the Permanent Dock.
   - **Demure, Minimal, Steady-State Universe:** The living wallpaper at `Plane 0` is the star (`65%–75%+` unobstructed exposure whenever resting). The goal is a demure, translucent, quiet UI that comes to the user — **"The UI comes to the user; the user does not move."**
   - **Physical Realism & Zero UI Jumping:** Surfaces never resize abruptly, teleport, bounce/spring childishly, recoil, or swap heights/positions unpredictably (`from centered, to down, to up`). Fixed overlays maintain a predictable steady spatial envelope; sub-panes/drawers slide or cross-fade smoothly inside or out without jarring layout shifts.
   - **Minimalism Without Loss of Capability:** Remove visual noise (unnecessary borders, helper text, redundant words, extra buttons) everywhere without hiding or removing capability or forcing cognitive effort.
   - **Single Unpolluted Vocabulary — Zero Unrequested Copy:**
     - **NEVER display the word `"Ticker"`** or `"To Ticker"` / `"To ..."` anywhere in user-facing UI, labels, tooltips, or accessibility strings.
     - **NEVER use `"Judge"`** for the Consensus & Summary Agent.
     - Do **not** inject unrequested words, titles, labels, hints, or artificial caps (`"Set Wallpaper"` -> `"Set"`; `"Unlock $4.99"` -> `[lock icon] $4.99`).
     - No navigation phrasing like `"To ..."` anywhere (users never "travel to" a screen; surfaces appear in view over the steady universe).
     - No artificial capacity limits or string/response truncations (`_cap_str` / arbitrary character or line caps).

---

## 2. Home View: Consolidated Columnar Consensus, Voting & Integrated Composer

### 2.1 Single Consolidated Wrapper (or No Wrapper) + Full-Width Embedded Composer
- Consolidate the home response comparison area and any open single-model conversation split pane inside **ONE fixed-position translucent glass container (or borderless zero-wrapper floating layout)** anchored cleanly above the Permanent Dock (`bottom: 78`).
- **Zero Gap & Zero Double Composer:** The global Composer sits **embedded end-to-end along the bottom of that consolidated container (or cleanly borderless with zero outer wrapper)** so there is NEVER a dead gap between comparison view and composer, and NEVER two stacked composers on screen.
- Opening `Conversations` (`history`) hides the Plane 1 Home overlay beneath it so only `Conversations`' own single 1-on-1 composer is visible.

### 2.2 Side-by-Side Columns Wrapping Into Additional Rows (Never Scroll)
- **Columns Side by Side, Wrapping Into Rows Below Once Hierarchy Is Established:** Unique simplified latest-message takeaways are laid out **side by side as columns** on equal footing (two columns side-by-side per row on mobile; rare `>2` unique viewpoints wrap cleanly into an additional **row below** — **NO horizontal carousel scroll and NO flat vertical stacked rows**).
  - *Why (User Principle):* Comparison requires hierarchy across items on equal footing side by side — a vertical stacked list destroys comparison hierarchy and turns headers into trivial exposition, and scrolling hides items from simultaneous comparison.
- **Same Prompt & Agent Script for Per-Response Summaries:**
  - Every model's simplified latest takeaway (`summaries[R_i]`) comes from the **same Consensus Summary Agent script & prompt** (derived objectively from user need + latest response message intent — zero fabricated differences or separate divergent summary scripts).
  - Models holding the same takeaway naturally share **one column header**.
- **Winning Column Treatment:**
  - Remove the separate redundant consensus preview row from Home (results are already directly legible in columns).
  - Pin a high-contrast cinematic **`Consensus`** badge directly onto the winning/majority column header (e.g., sharp monochrome black/white editorial pill with subtle contrast elevation — informational spotlight for attention, never "good vs bad" judgment).
  - Display the **group ratio** (`3/6`, `2/6`, `1/6`) directly on each column — **never** raw parenthesized counts like `(2)`.

### 2.3 Colored Model Abbreviation Badges & Group Selector Toggle -> Collapsible Composer Model Ribbon
- Directly under each column's simplified summary header sit compact, **distinctly color-coded model badges** using recognizable short names/abbreviations (`Bolt`, `Super`, `Nano`, `Ultra`, `Mistral`, `MM3`, `GLM`, etc. or distinctive initials/pills) corresponding to each model holding that position.
  - Clicking any individual model badge opens that model's persistent conversation view inside the consolidated wrapper (until closed).
- **Group Toggle (`Elevated / Lit` vs `Recessed / Dim`):**
  - Each column group includes a clear interactive **Group Selector Toggle** (lit & slightly elevated when active/included for the next prompt; dimmed & recessed when excluded — subtle optical recession, not harsh dark blackout).
  - **Default Follow-Up Selection:** By default after sending a prompt, all active models are auto-selected (`active`) so simply typing a follow-up in the global composer replies to all of them.
- **Collapsible Horizontal Model Selector Ribbon in Composer:**
  - Directly above the global composer input pill sits a **collapsible horizontal model selector ribbon** spanning the composer width (models styled as sleek fighting-game / vertical file-tab badges or matching compact colored abbreviation ornaments).
  - Toggling a group **off** in the columns above smoothly animates its models **disappearing** from (or sliding/fading out of / dimming cleanly inside) the composer selector ribbon so the user immediately sees which models will receive the next follow-up.
  - Toggling the group **on** smoothly re-adds them; users can also tap individual model tabs inside the collapsible ribbon for granular per-model toggle control.

### 2.4 Composer Chromatics
- Crisp bright **`+`** options button (never dull/faded).
- Luminous **glowing white orb** send button (`Colors.white` glow + crisp arrow icon).
- Mode options tray (`New Conversation`, `Attach`, `Internet`, `Research`, `Deep Research`, `Voice Chat`, `Private`) opens smoothly with bright crisp icons.

---

## 3. Navigation Chrome (`PermanentNavBar` & Left `SideNavRail`)

- **No Individual Circular Cages/Halos:**
  - Never wrap each icon in the Bottom Permanent Dock, Left Side Nav Rail, or Theme Gallery `×` button in its own circular border ring / halo cage (`Border.all` circles around every icon look cramped and suffocating).
  - Instead, let crisp, sleek icons breathe directly inside a single unified dark frosted glass capsule (Windows/macOS/visionOS aesthetic dock feel), using subtle icon scale / active glow only to indicate selection — or deliberate floating glass elevation only where intended.
- Left Side Nav Rail stays docked mid-left with generous vertical breathing room (never pinned flush to top-left screen edge).
- Bottom Dock remains the single permanent surface (`Chat`, `Apps`, `Settings`).

---

## 4. `Conversations` Window (Isolated 1-on-1 Workspace)

- **Clean `Today / Yesterday / 7d / Older` Session List + `+` New 1-on-1 Chat:**
  - Dedicated space for isolated 1-on-1 conversations with auto-named titles derived from prompts/messages — zero wasted consensus tokens.
  - Slide-out preview pane contains clean `1-on-1` chat bubbles, back button (`<`), model label, and **one** embedded composer at the foot.
  - **No multi-model chip voting box** or `"To Ticker"` button inside `Conversations`.
  - When `Conversations` is open, hide Plane 1 Home behind it so double stacked composers never occur.

---

## 5. `Theme Gallery` & `Premium Theme Market`

### 5.1 Typography (`Fraunces`, `Geist` & `Public Sans`)
- Use **`Fraunces`** serif (`assets/fonts/Fraunces-Variable.ttf`, matching the editorial `"Aerial Ochre"` visual look) for bottom-left theme & wallpaper titles inside thumbnails/cards (with subtle numeric index e.g. `01 / 07` cleanly).
- Use **`Geist`** (`assets/fonts/Geist-*.ttf`) for UI badges, ratios, track wheel labels, and model abbreviations.

### 5.2 Theme Gallery (`WindowlessThemeScroller`)
- **Zero Black Letterbox Bars & `BoxFit.fill`:** Fill gallery cards edge-to-edge cleanly using **`BoxFit.fill`** (NEVER cropping artwork with `BoxFit.cover`, and NEVER creating black letterbox bars with mismatched `BoxFit.contain`).
- **User-Configurable Starting Theme:** Exposed directly in `/config` (`Starting Wallpaper / Theme`) so the starting theme is explicitly user-selected.
- **No Separate Posters Behind Video:** Video themes stream directly (paused/playing video frames serve as their own thumbnail); static themes render cleanly with `BoxFit.fill`.
- **Title Inside Bottom-Left Corner** in **`Fraunces`** font.
- **`Set` Action Button:** Frosted visionOS dark translucent glass capsule (`✓ Set`) — **never** a flat plain solid white button.
- **`×` Close Button:** Clean glyph in top-left corner without heavy opaque circular border cage.

### 5.3 Premium Theme Market (`PremiumThemeMarketView`)
- **Dark Ambient Stage (`BuilderAmbientFilter` Dim Layer):** Dark atmospheric overlay backing the CoverFlow stage, while playing the selected preview's live video smoothly both in the dimmed background and crisply in the unobstructed center cover card (`BoxFit.fill`).
- **No Poster-Behind-Video Double Loading:**
  - Videos stream directly from Cloudflare Workers; paused video frame **is** the thumbnail (zero extra `prewarmThemes` image fetch or stacked raster image behind the stream).
  - **Strict Focus Lifecycle:** Play ONLY the single focused active video; switching selection immediately pauses the previous video and starts the new one; closing/leaving the screen immediately pauses/releases video playback.
- **Left Vertical Category Slot-Machine Scroller with Edge-Fade Blur:**
  - Compact sleek vertical category selector on the left (41923-inspired), floating with **optical directional edge-fade blur** (`ImageFiltered` blur gradient + frosted glass dissolve) so outer categories soften naturally into depth, sliding smoothly like a slot machine and rotating the horizontal CoverFlow carousel smoothly on category switch.
  - Top search bar (`Search...`) + dismiss `×`: non-matching covers smoothly fade out and matching covers shift cleanly into view (`AnimatedOpacity` / smooth transitions — no popping/recoil).
- **Minimal Locked Price Pill (No `"Unlock"` Text):**
  - Regular locked state renders solely `[clean padlock icon] $4.99` — remove the redundant word `"Unlock"`.
  - Show `Set` only on unlocked packs (or discrete owner bypass when `ThemePackStore.instance.bypass` is active).
- **Bottom-Left Title in `Fraunces` Font** inside each CoverFlow card + pure typographic vertical track wheel below.

---

## 6. In-App Surfaces & Figma 1:1 Fidelity

1. **Video Player (`VideoWindow`, Figma Node `417-8630` — `vision_spatial_video_player.png`):**
   - Rounded picture window with bottom dark frosted floating control capsule:
     - Top row inside capsule: `MM:SS` current time | clean blue progress scrubber track (`#0A84FF`) | `MM:SS` duration.
     - Bottom row inside capsule: `[previous / skip -10]` · centered bright **white circular Play/Pause orb** · `[next / skip +10]` · Title · `[Spatial 3D Audio]` glass badge · `[Volume]` · `[Fullscreen]`.
2. **Files Browser (`Figma vision_sidebar_table.png`):** Bounded spatial glass window matching `vision_sidebar_table` sidebar + content table.
3. **Discover (`Grok Imagine Discover Market`):** Bounded centered spatial window with `Featured Pictures`, category chips, staggered masonry native-aspect image cards (`BoxFit.contain`/`fitWidth`), heart & save pills, bottom embedded `"Imagine a new picture..."` bar.
4. **In-App Browser Sheet:** Compact mobile spatial footprint (`~33%` slimmer/shorter than full width/height so wallpaper stays framed around it) with bottom navigation toolbar + frosted glass chrome.
5. **Settings Overlay:** Borderless translucent floating projection over wallpaper (no heavy card frame/box).
6. **Clean Glass & Unprocessed Assets:** Zero thick opaque shadow borders, zero unintended haze filters, zero destructive cover-crop distortion of user images (`BoxFit.contain` + blur backdrop fill when aspect differs in masonry/stage frames).

---

## 7. Backend & `/config` Configurator Rules

- Light, calm System Preferences aesthetic (non-cyber), reorderable sections (`↑`/`↓` + drag `⠿`).
- Rename all UI labels from `"Judge"` -> **`Consensus & Summary Agent`** (`Primary Consensus Summary Agent`, `Fallback Consensus Summary Agents`, `Agent Output Limit`, `Agent Timeout`).
- Single unified Consensus & Summary Agent execution chain honoring user-configured `primary` + `fallback` models and timeout first (no hardcoded priority list bypassing user selection).
- Expose full prompt & formatting templates without arbitrary response length/char caps (`0` = unlimited).

---

## 8. Execution & Delivery Gate (For Agents)

- **Host & Verify Strictly in Mobile Viewport (`9:16` iPhone 16 Pro):** Inspect real screenshots after every build (`0` clipping, `0` overlapping composers, `0` `"Ticker"` / `"To ..."` strings, `0` letterbox bars, `0` double-stacked posters).
- **Cloudflare / Live Presentation:** Verify app runs live cleanly and present real verified screenshots alongside working links (never describe text-only imaginary UI or cherry-pick).
- **Zero Technical Jargon in User Replies:** Describe visual experience and verified behavior cleanly alongside embedded evidence screenshots.
