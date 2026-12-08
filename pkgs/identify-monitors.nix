{
  stdenvNoCC,
  writeText,
  python3,
  gtk4,
  gtk4-layer-shell,
  gobject-introspection,
  wrapGAppsHook4,
}:
let
  python = python3.withPackages (ps: [
    ps.pygobject3
    ps.pycairo
  ]);

  script = writeText "identify-monitors.py" ''
    #!${python}/bin/python3
    """Show each monitor's name on that monitor for a few seconds."""

    import sys
    from ctypes import CDLL

    # Has to be loaded before GTK pulls in libwayland-client.
    CDLL("${gtk4-layer-shell}/lib/libgtk4-layer-shell.so")

    import cairo
    import gi

    gi.require_version("Gdk", "4.0")
    gi.require_version("Gtk", "4.0")
    gi.require_version("Gtk4LayerShell", "1.0")
    from gi.repository import Gdk, GLib, Gtk
    from gi.repository import Gtk4LayerShell as LayerShell

    CSS = """
    window { background: transparent; }
    .card {
      background: rgba(0, 0, 0, 0.8);
      color: white;
      border-radius: 16px;
      padding: 32px 64px;
    }
    .name { font-size: 96px; font-weight: bold; }
    .description { font-size: 24px; }
    """


    def show(monitor):
        window = Gtk.Window()
        LayerShell.init_for_window(window)
        LayerShell.set_namespace(window, "identify-monitors")
        LayerShell.set_layer(window, LayerShell.Layer.OVERLAY)
        LayerShell.set_monitor(window, monitor)

        card = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        card.add_css_class("card")
        for text, css_class in (
            (monitor.get_connector(), "name"),
            (monitor.get_description(), "description"),
        ):
            label = Gtk.Label(label=text or "")
            label.add_css_class(css_class)
            card.append(label)
        window.set_child(card)

        # An empty input region lets clicks through to whatever is below.
        window.connect(
            "map", lambda w: w.get_surface().set_input_region(cairo.Region())
        )
        window.present()


    seconds = int(sys.argv[1]) if len(sys.argv) > 1 else 5

    Gtk.init()
    display = Gdk.Display.get_default()
    provider = Gtk.CssProvider()
    provider.load_from_string(CSS)
    Gtk.StyleContext.add_provider_for_display(
        display, provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
    )

    for monitor in display.get_monitors():
        show(monitor)

    loop = GLib.MainLoop()
    GLib.timeout_add_seconds(seconds, loop.quit)
    loop.run()
  '';
in
stdenvNoCC.mkDerivation {
  name = "identify-monitors";
  dontUnpack = true;

  nativeBuildInputs = [
    gobject-introspection
    wrapGAppsHook4
  ];
  buildInputs = [
    gtk4
    gtk4-layer-shell
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 ${script} $out/bin/identify-monitors
    runHook postInstall
  '';

  meta.mainProgram = "identify-monitors";
}
