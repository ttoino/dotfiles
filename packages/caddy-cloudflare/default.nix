{ caddy, sources, ... }:

caddy.withPlugins {
  plugins = [ "github.com/caddy-dns/cloudflare@${sources.caddy-cloudflare.version}" ];
  hash = "sha256-i43rOra4tvTQJzl9Zw+yQTLYwt37XxJWzsU9YG9Jev8=";
}
