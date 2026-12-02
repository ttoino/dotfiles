{
  systemd.user.slices.agents = {
    Unit.Description = "Agentic workloads";
    Slice = {
      MemoryHigh = "60%";
      MemoryMax = "75%";
      MemorySwapMax = "50%";
      ManagedOOMSwap = "kill";
      CPUWeight = 50;
      IOWeight = 50;
    };
  };
}
