_: {
  programs.ssh = {
    enable = true;
    settings = {
      "minecraft" = {
        HostName = "192.168.1.30";
        User = "hushh";
      };
    };
  };
}
