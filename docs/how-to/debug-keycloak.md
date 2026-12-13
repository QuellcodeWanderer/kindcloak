# How to debug Keycloak with your IDE

Use this to set breakpoints in Keycloak code that runs in the cluster.

## 1. Deploy with the debug port open

```bash
make deploy KEYCLOAK_DEBUG=1
```

Keycloak restarts with the Java debug wire protocol (JDWP) listening on port 5005. The
port is published on your machine as `localhost:5005` (`KEYCLOAK_DEBUG_PORT`).

To debug the startup itself, let the JVM wait for the debugger:

```bash
make deploy KEYCLOAK_DEBUG=1 KEYCLOAK_DEBUG_SUSPEND=1
```

The pod then stays not-ready until a debugger attaches, and `make deploy` waits for that
without a timeout (`ROLLOUT_TIMEOUT` does not apply). Keycloak starts two JVMs one
after the other – the first prepares the server for PostgreSQL, the second runs it – and
both wait. Attach, let the first one finish, and attach again when the debugger
disconnects; breakpoints in request handling are hit in the second JVM.

## 2. Attach your IDE

Open the Keycloak source tree **at the commit the cluster is running** and create a
remote debug configuration:

| IDE | Where | Settings |
|---|---|---|
| IntelliJ IDEA | *Run → Edit Configurations → + → Remote JVM Debug* | Host `localhost`, port `5005` |
| VS Code | `launch.json`, type `java`, request `attach` | `hostName: localhost`, `port: 5005` |
| Eclipse | *Debug Configurations → Remote Java Application* | Host `localhost`, port `5005` |

Start the configuration. Breakpoints in `services`, `server-spi` and the other modules
are hit as soon as a request reaches that code.

## 3. Turn it off again

```bash
make deploy
```

Without `KEYCLOAK_DEBUG=1` the port is closed again.

## Notes

- **Use a single replica.** With several replicas the debug port reaches a random pod.
  Do not combine `KEYCLOAK_DEBUG=1` with the `ha` scenario.
- **Paused pods are not restarted.** While debugging is enabled, the liveness probe
  tolerates a JVM that is stopped at a breakpoint.
- **Source must match.** If lines do not line up, rebuild and redeploy (`make kc`) so
  that the cluster runs exactly your working copy.
- **Hot swap** of method bodies works through the debugger as usual; it is lost when the
  pod restarts. For anything else use
  [`make kc-patch`](iterate-on-a-keycloak-change.md).
- To make debugging permanent for your lab, put `KEYCLOAK_DEBUG=1` into
  `config/local.env`.

## Related

- [Iterate quickly on a Java change](iterate-on-a-keycloak-change.md)
- [Build Keycloak from source and run it](build-keycloak-from-source.md)
