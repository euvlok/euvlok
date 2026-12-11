_: {
  systemd.slices.gaming = {
    description = "Prefer keeping game memory in RAM";
    sliceConfig = {
      # Best-effort protection; swap remains available under memory pressure.
      MemoryLow = "8G";
      CPUWeight = 200;
      IOWeight = 200;
      ManagedOOMPreference = "omit";
    };
  };
}
