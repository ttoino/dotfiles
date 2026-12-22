{ config, lib, ... }:
let
  toOpencodeEnvPath = secret: "{file:${builtins.replaceStrings [ "\${" ] [ "{env:" ] secret.path}}";
in
{
  programs.opencode = {
    context = lib.mkAfter (builtins.readFile ./context.md);

    settings = {
      mcp.servers = {
        github = {
          disabled = false;
          environment.GITHUB_PERSONAL_ACCESS_TOKEN = toOpencodeEnvPath config.age.secrets.github-mcp-pat;
        };
        material = {
          type = "remote";
          url = "https://material.mcp.toino.pt/mcp";
          timeout.execution = 600000;
        };
      };

      model = "opencode-go/deepseek-v4.1-flash";

      providers = {
        cloudflare-ai-gateway.settings = {
          accountId = "e024e5a1e487a3d3a07815b431986107";
          gatewayId = "opencode";
          gatewayApiKey = toOpencodeEnvPath config.age.secrets.opencode-cf-ai-gw-api-key;
        };

        opencode-go.settings.apiKey = toOpencodeEnvPath config.age.secrets.opencode-go-api-key;
      };
    };
  };

  ooo.opencode.passwordFile = config.age.secrets.opencode-server-password.path;

  age.secrets = {
    github-mcp-pat.rekeyFile = ./github_mcp_pat.age;
    opencode-cf-ai-gw-api-key.rekeyFile = ./cf_ai_gw_api_key.age;
    opencode-go-api-key.rekeyFile = ./opencode_go_api_key.age;
    opencode-server-password.rekeyFile = ./opencode_server_password.age;
  };
}
