#!/bin/sh
set -eu

image=${1:?Usage: docker-smoke-test.sh IMAGE}
port=${SMOKE_PORT:-3000}
docker_network=${SMOKE_DOCKER_NETWORK:-}
container_id=

cleanup() {
  if [ -n "$container_id" ] && docker container inspect "$container_id" >/dev/null 2>&1; then
    docker rm --force "$container_id" >/dev/null
  fi
}

trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

if [ -n "$docker_network" ]; then
  container_id=$(docker run --detach --network "$docker_network" "$image")
  base_url=http://127.0.0.1:3000
else
  container_id=$(docker run --detach --publish "127.0.0.1:${port}:3000" "$image")
  base_url="http://127.0.0.1:${port}"
fi

assert_http_200() {
  status=$(curl --silent --output /dev/null --write-out '%{http_code}' "$1")
  if [ "$status" != "200" ]; then
    echo "Expected HTTP 200 from $1, got $status" >&2
    return 1
  fi
}

ready=0
attempt=0
while [ "$attempt" -lt 30 ]; do
  if curl --fail --silent "${base_url}/" >/dev/null; then
    ready=1
    break
  fi
  attempt=$((attempt + 1))
  sleep 1
done

if [ "$ready" -ne 1 ]; then
  docker logs "$container_id" >&2
  echo "Container did not become ready on port ${port}" >&2
  exit 1
fi

assert_http_200 "${base_url}/"
root_response=$(curl --fail --silent --show-error "${base_url}/")
ROOT_RESPONSE="$root_response" node -e '
  const assert = require("node:assert/strict");
  assert.deepEqual(JSON.parse(process.env.ROOT_RESPONSE), {
    mensaje: "API de notas CESA7000"
  });
'

assert_http_200 "${base_url}/media?notas=5,7,9"
media_response=$(curl --fail --silent --show-error "${base_url}/media?notas=5,7,9")
MEDIA_RESPONSE="$media_response" node -e '
  const assert = require("node:assert/strict");
  assert.deepEqual(JSON.parse(process.env.MEDIA_RESPONSE), {
    media: 7,
    aprobado: true
  });
'

echo "Docker smoke tests passed at ${base_url}"
