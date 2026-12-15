// The existing Pages hostname remains the browser origin and the native client's binding identity.
const publicOrigin = 'https://ai-quota-bar.pages.dev';
const keyHeader = 'x-aqb-gateway-key';
const provisionHeader = 'x-aqb-authorized-provisioning';
const ipHeader = 'x-aqb-gateway-client-ip';

function withOrigin(request, origin, headers) {
  const url = new URL(request.url);
  const target = new URL(origin);
  target.pathname = url.pathname;
  target.search = url.search;
  return new Request(new Request(target, request), {headers, redirect:'manual'});
}

export function syncGateway(request, env, next, send = fetch) {
  const origin = env.SYNC_BACKEND_ORIGIN;
  const key = env.SYNC_GATEWAY_KEY;
  if (!origin && !key) return next(request, env);
  const url = new URL(request.url);
  const api = url.pathname.startsWith('/v1/') || url.pathname === '/healthz';
  if (origin && !api) return next(request, env);
  if (!key || key.length < 32) return new Response(null, {status:503});
  const headers = new Headers(request.headers);
  const provisioning = url.pathname === '/v1/usage/devices' || url.pathname === '/v1/usage/devices/revoke';
  if (origin) {
    const backend = new URL(origin);
    if (backend.protocol !== 'https:' || backend.origin !== origin || origin === publicOrigin)
      return new Response(null, {status:503});
    if (url.origin !== publicOrigin) return new Response(null, {status:403});
    headers.set(keyHeader, key);
    headers.set(ipHeader, headers.get('cf-connecting-ip') || 'local');
    headers.delete(provisionHeader);
    if (provisioning) {
      const admin = env.USAGE_ADMIN_TOKEN;
      if (!admin || admin.length < 32 || admin === env.SYNC_TOKEN ||
          headers.get('authorization') !== 'Bearer ' + admin) {
        return Response.json({error:'unauthorized'}, {status:401});
      }
      headers.delete('authorization');
      headers.set(provisionHeader, '1');
    }
    // Never automatically follow a redirect with the gateway key or a device credential.
    return send(withOrigin(request, origin, headers));
  }
  if (!api || headers.get(keyHeader) !== key) return new Response(null, {status:403});
  headers.set('cf-connecting-ip', headers.get(ipHeader) || 'local');
  if (provisioning) {
    if (headers.get(provisionHeader) !== '1') return Response.json({error:'unauthorized'}, {status:401});
    headers.set('authorization', 'Bearer ' + env.USAGE_ADMIN_TOKEN);
  }
  headers.delete(provisionHeader);
  headers.delete(keyHeader);
  headers.delete(ipHeader);
  return next(withOrigin(request, publicOrigin, headers), env);
}
