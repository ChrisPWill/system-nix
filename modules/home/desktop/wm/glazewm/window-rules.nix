[
  {
    commands = ["ignore"];
    match = [
      {window_process.equals = "yasb";}
      {window_process.equals = "Flow.Launcher";}
      {window_process.regex = "(?i)^(steam|steamwebhelper|EpicGamesLauncher|GameBar|GameBarFTServer)$";}
      {
        window_title.regex = "(?i)picture.in.picture";
        window_class.regex = "^(Chrome_WidgetWin_1|MozillaDialogClass)$";
      }
    ];
  }
  {
    commands = ["set-floating --centered"];
    match = [{window_class.equals = "#32770";}];
  }
]
