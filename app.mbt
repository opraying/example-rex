///|
/// Pure `native+js` MoonBit split-pane terminal multiplexer (`example-rex`).

///|
pub(all) enum RexPortMsg {
  NewTab
  SelectTab(Int32)
  CloseTab(Int32)
  SplitH
  SplitV
  ClosePane
  FocusNextPane
  ToggleZoom
  ToggleChrome
  NudgeRatio(Double)
  SetCmdDraft(String)
  ExecCmd(String)
}

///|
pub(all) struct RexPortModel {
  mux : @terminal.MuxState
  sessions : Map[Int32, @terminal.PtySession]
  focus : @focus.FocusController
  host_name : String
  chrome_visible : Bool
  cmd_draft : String
  viewport_w : Double
  viewport_h : Double
  rev : Int32
}

///|
fn ensure_session_for_pane(
  sessions : Map[Int32, @terminal.PtySession],
  pane_id : Int32,
  host_name : String,
) -> @terminal.PtySession {
  match sessions.get(pane_id) {
    Some(s) => s
    None => {
      let created = @terminal.PtySession::in_memory_shell(
        hostname=host_name,
        cols=56,
        rows=10,
      )
      sessions.set(pane_id, created)
      created
    }
  }
}

///|
fn sync_focus_targets(
  focus : @focus.FocusController,
  mux : @terminal.MuxState,
) -> Unit {
  if mux.tabs.length() == 0 {
    return
  }
  let tab = mux.tabs[mux.active_tab]
  let leaves = @terminal.panes_of(tab.root)
  for leaf in leaves {
    focus.register_focusable(leaf.id)
  }
  ignore(focus.focus(tab.focus_pane_id))
}

///|
fn find_first_split_id(node : @terminal.PaneTree) -> Int32? {
  match node {
    Leaf(_) => None
    Split(id~, ..) => Some(id)
  }
}

///|
pub fn initial_rex_port_model() -> RexPortModel {
  let mux = @terminal.MuxState::new()
  let sessions : Map[Int32, @terminal.PtySession] = Map([])
  let focus = @focus.FocusController::new()
  let host_name = "This Mac"
  let first_id = mux.tabs[0].focus_pane_id
  ignore(ensure_session_for_pane(sessions, first_id, host_name))
  sync_focus_targets(focus, mux)
  {
    mux,
    sessions,
    focus,
    host_name,
    chrome_visible: true,
    cmd_draft: "",
    viewport_w: 960.0,
    viewport_h: 640.0,
    rev: 0,
  }
}

///|
pub fn update_rex_port(
  ctx : @effect_ui.UpdateCtx[Unit, RexPortModel, RexPortMsg, @effect_ui.NoEnv],
  msg : RexPortMsg,
) -> @effect_ui.UpdateStep[RexPortModel, RexPortMsg, @effect_ui.NoEnv] {
  let m = ctx.model()
  match msg {
    NewTab => {
      let pid = m.mux.new_tab()
      ignore(ensure_session_for_pane(m.sessions, pid, m.host_name))
      sync_focus_targets(m.focus, m.mux)
    }
    SelectTab(idx) => {
      ignore(m.mux.select_tab(idx))
      sync_focus_targets(m.focus, m.mux)
    }
    CloseTab(idx) => {
      ignore(m.mux.close_tab(idx))
      sync_focus_targets(m.focus, m.mux)
    }
    SplitH =>
      match m.mux.split_active(Horizontal) {
        Some(pid) => {
          ignore(ensure_session_for_pane(m.sessions, pid, m.host_name))
          sync_focus_targets(m.focus, m.mux)
        }
        None => ()
      }
    SplitV =>
      match m.mux.split_active(Vertical) {
        Some(pid) => {
          ignore(ensure_session_for_pane(m.sessions, pid, m.host_name))
          sync_focus_targets(m.focus, m.mux)
        }
        None => ()
      }
    ClosePane => {
      ignore(m.mux.close_active_pane())
      sync_focus_targets(m.focus, m.mux)
    }
    FocusNextPane => {
      ignore(m.mux.focus_next_pane())
      sync_focus_targets(m.focus, m.mux)
    }
    ToggleZoom => ignore(m.mux.toggle_zoom())
    ToggleChrome =>
      return ctx.set({ ..m, chrome_visible: !m.chrome_visible, rev: m.rev + 1, })
    NudgeRatio(delta) =>
      if m.mux.tabs.length() > 0 {
        match find_first_split_id(m.mux.tabs[m.mux.active_tab].root) {
          Some(sid) => m.mux.set_ratio(sid, 0.5 + delta)
          None => ()
        }
      }
    SetCmdDraft(s) => return ctx.set({ ..m, cmd_draft: s, rev: m.rev + 1, })
    ExecCmd(raw) => {
      let cmd = if raw.trim().length() > 0 { raw } else { m.cmd_draft }
      if cmd.trim().length() > 0 && m.mux.tabs.length() > 0 {
        let fid = m.mux.tabs[m.mux.active_tab].focus_pane_id
        let sess = ensure_session_for_pane(m.sessions, fid, m.host_name)
        sess.exec(cmd)
      }
      return ctx.set({ ..m, cmd_draft: "", rev: m.rev + 1, })
    }
  }
  ctx.set({ ..m, rev: m.rev + 1, })
}

///|

///|
let rex_port_msg_key : @view.SlotKey[RexPortMsg] = @view.SlotKey::new()

///|
pub fn view_rex_port(
  model : RexPortModel,
) -> @view.ViewNode[RexPortMsg, @view.NoEnv] {
  @components.with_kit_ctx(content_key=rex_port_msg_key, fn(ctx) {
    let pal = @theme.resolve_palette(Terminal, Dark)
    let leaves = model.mux.layout_active(model.viewport_w, model.viewport_h)
    let active_tab = model.mux.tabs[model.mux.active_tab]

    let tab_chips : Array[@view.ViewNode[RexPortMsg, @view.NoEnv]] = []
    for i = 0; i < model.mux.tabs.length(); i = i + 1 {
      let idx = i
      let tab = model.mux.tabs[idx]
      let sel = idx == model.mux.active_tab
      tab_chips.push(
        @components.button(
          ctx,
          tab.title,
          size="sm",
          variant=if sel { "primary" } else { "secondary" },
          on_press_msg=SelectTab(idx),
          msg_key=rex_port_msg_key,
          testid="rex-tab-\{idx}",
        ),
      )
    }

    let pane_cards : Array[@view.ViewNode[RexPortMsg, @view.NoEnv]] = []
    for leaf in leaves {
      let is_focused = leaf.id == active_tab.focus_pane_id
      let sess = ensure_session_for_pane(
        model.sessions,
        leaf.id,
        model.host_name,
      )
      let term_lines : Array[@view.ViewNode[RexPortMsg, @view.NoEnv]] = []
      for line in sess.screen.visible_lines() {
        if line != "" {
          term_lines.push(@view.label(line, class="text-xs text-emerald-300"))
        }
      }
      pane_cards.push(
        @view.vstack(
          testid="rex-pane-\{leaf.id}",
          class="flex-1 rounded-lg p-3 gap-1 border " +
            (if is_focused { "border-emerald-400" } else { "border-slate-800" }) +
            " bg-[\{@components.hex6(pal.surface)}]",
          [
            @view.hstack(class="w-full items-center justify-between", [
              @view.label(
                "\{leaf.title} (\{leaf.bounds.w.to_int()}x\{leaf.bounds.h.to_int()})",
                class="text-xs font-bold text-white",
              ),
              @components.badge(
                ctx,
                label=if active_tab.zoom_pane_id == Some(leaf.id) {
                  "ZOOM"
                } else if is_focused {
                  "FOCUS"
                } else {
                  "IDLE"
                },
                tone=if is_focused { "success" } else { "neutral" },
              ),
            ]),
            @view.vstack(class="gap-1", term_lines),
          ],
        ),
      )
    }

    let panel_bg = "bg-[\{@components.hex6(pal.panel)}]"
    let top_bar = if model.chrome_visible {
      @view.hstack(
        testid="rex-chrome-bar",
        class="h-11 w-full px-3 items-center justify-between gap-2 \{panel_bg}",
        [
          @view.hstack(class="items-center gap-2", [
            @view.label(
              "Rex Port · \{model.host_name}",
              class="text-xs font-bold text-white",
              testid="rex-title",
            ),
            @view.hstack(class="gap-1", tab_chips),
          ]),
          @view.hstack(class="gap-1", [
            @components.button(
              ctx,
              "+ Tab",
              size="sm",
              variant="secondary",
              on_press_msg=NewTab,
              msg_key=rex_port_msg_key,
              testid="btn-new-tab",
            ),
            @components.button(
              ctx,
              "Split H",
              size="sm",
              variant="secondary",
              on_press_msg=SplitH,
              msg_key=rex_port_msg_key,
              testid="btn-split-h",
            ),
            @components.button(
              ctx,
              "Split V",
              size="sm",
              variant="secondary",
              on_press_msg=SplitV,
              msg_key=rex_port_msg_key,
              testid="btn-split-v",
            ),
            @components.button(
              ctx,
              "Zoom",
              size="sm",
              variant="secondary",
              on_press_msg=ToggleZoom,
              msg_key=rex_port_msg_key,
              testid="btn-zoom",
            ),
            @components.button(
              ctx,
              "Next",
              size="sm",
              variant="ghost",
              on_press_msg=FocusNextPane,
              msg_key=rex_port_msg_key,
              testid="btn-next-pane",
            ),
            @components.button(
              ctx,
              "Close Pane",
              size="sm",
              variant="danger",
              on_press_msg=ClosePane,
              msg_key=rex_port_msg_key,
              testid="btn-close-pane",
            ),
          ]),
        ],
      )
    } else {
      @view.hstack(class="h-7 px-3 items-center justify-between \{panel_bg}", [
        @components.button(
          ctx,
          "Show Chrome",
          size="sm",
          variant="ghost",
          on_press_msg=ToggleChrome,
          msg_key=rex_port_msg_key,
        ),
      ])
    }

    @view.vstack(
      testid="rex-port-root",
      class="w-full h-full flex-col bg-[\{@components.hex6(pal.canvas)}]",
      [
        top_bar,
        @view.hstack(class="flex-1 w-full p-2 gap-2", pane_cards),
        @view.hstack(class="h-10 w-full px-3 items-center gap-2 \{panel_bg}", [
          @view.text_field(
            value=model.cmd_draft,
            placeholder="Run command (e.g. uname, help, echo ok)",
            class="flex-1 h-7 px-2 rounded bg-slate-800 text-white text-xs",
            on_edit=fn(s) { SetCmdDraft(s) },
            on_submit=fn(s) { ExecCmd(s) },
            testid="rex-cmd-input",
          ),
          @components.button(
            ctx,
            "Run",
            size="sm",
            variant="primary",
            on_press_msg=ExecCmd(""),
            msg_key=rex_port_msg_key,
            testid="btn-run-cmd",
          ),
        ]),
      ],
    )
  })
}

///|
pub fn rex_port_comp() -> @effect_ui.UiComp[
  Unit,
  RexPortModel,
  RexPortMsg,
  @effect_ui.NoEnv,
] {
  @effect_ui.unit_component(
    "RexPort",
    shares=[@components.app_kit_env_share()],
    init=fn(ctx) { ctx.set(initial_rex_port_model()) },
    update=update_rex_port,
    view=fn(_ctx, model) { view_rex_port(model) },
  )
}

///|
pub fn app() -> @view.ViewNode[Unit, @view.NoEnv] {
  @effect_ui.ViewCtx::make(()).child(rex_port_comp(), ())
}
