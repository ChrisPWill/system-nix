{glazewm}: {
  watch_stylesheet = false;
  watch_config = false;
  update_check = false;

  bars.desktop = {
    enabled = true;
    screens = ["*"];
    alignment = {
      position = "top";
      center = true;
    };
    dimensions = {
      width = "100%";
      height = 30;
    };
    window_flags = {
      always_on_top = false;
      windows_app_bar = true;
    };
    widgets = {
      left =
        (
          if glazewm
          then ["workspaces"]
          else []
        )
        ++ ["active_window"];
      center = ["clock"];
      right = ["media" "cpu" "memory" "gpu" "network" "volume"];
    };
  };

  widgets = {
    workspaces = {
      type = "glazewm.workspaces.GlazewmWorkspacesWidget";
      options = {
        hide_if_offline = true;
        monitor_exclusive = true;
        enable_scroll_switching = false;
      };
    };
    active_window = {
      type = "yasb.active_window.ActiveWindowWidget";
      options = {
        label = "{win[title]}";
        monitor_exclusive = true;
        max_length = 40;
      };
    };
    clock = {
      type = "yasb.clock.ClockWidget";
      options.label = "{%a %d %b  %H:%M}";
    };
    cpu = {
      type = "yasb.cpu.CpuWidget";
      options = {
        label = "CPU {info[percent][total]}%";
        update_interval = 5000;
      };
    };
    memory = {
      type = "yasb.memory.MemoryWidget";
      options = {
        label = "RAM {virtual_mem_percent}%";
        update_interval = 5000;
      };
    };
    gpu = {
      type = "yasb.gpu.GpuWidget";
      options = {
        label = "GPU {info[utilization]}%";
        label_alt = "GPU {info[temp]}°C";
        update_interval = 10000;
        callbacks.on_right = "toggle_label";
      };
    };
    network = {
      type = "yasb.traffic.TrafficWidget";
      options = {
        label = "↓ {download_speed} ↑ {upload_speed}";
        update_interval = 5000;
      };
    };
    volume = {
      type = "yasb.volume.VolumeWidget";
      options = {
        label = "VOL {level}";
        callbacks = {
          on_left = "toggle_volume_menu";
          on_right = "toggle_mute";
        };
      };
    };
    media = {
      type = "yasb.media.MediaWidget";
      options = {
        label = "{title}";
        hide_empty = true;
        show_thumbnail = false;
      };
    };
  };
}
