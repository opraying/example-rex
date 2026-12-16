///|
test "example-rex manages tabs, nested splits, zoom, VT commands, and CoLayer mount" {
  let engine = @effect_ui.TestEngine::new()
  let rt = engine.mount(rex_port_comp())

  assert_eq(rt.current_model().mux.tabs.length(), 1)
  assert_true(engine.click("btn-split-h"))
  assert_eq(@terminal.panes_of(rt.current_model().mux.tabs[0].root).length(), 2)
  assert_true(engine.click("btn-new-tab"))
  assert_eq(rt.current_model().mux.tabs.length(), 2)

  assert_true(engine.submit("rex-cmd-input", "echo rex-mbt-ok"))
  let fid = rt.current_model().mux.tabs[1].focus_pane_id
  let out = rt.current_model().sessions.get(fid).unwrap().screen
    .visible_lines()
    .join("\n")
  assert_true(out.contains("rex-mbt-ok"))

  assert_true(engine.click("btn-zoom"))
  assert_true(rt.current_model().mux.tabs[1].zoom_pane_id is Some(_))
  rt.unmount()

  @theme.reset_app_theme()
  let mock = @testing.MockNativeHost::new(viewport_w=960.0, viewport_h=640.0)
  let session = @testing.NativeSession::mount_view(mock.host_ops(), fn() {
    app()
  })
  ignore(session.step_frame(16.0))
  assert_true(mock.snapshot_json().stringify().contains("Rex Port"))
  session.close()
}
