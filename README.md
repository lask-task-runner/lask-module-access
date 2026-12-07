# lask-module-access

Named access constraints for [Lask](https://github.com/lask-task-runner/lask), to write after `within`, and the destinations of the services a task reaches, to give to `egress`. `lask check` proves before anything runs that a task stays within what it says (lask spec 10.11).

```lask
import * as access from "access"
import * as tools from "tools"

// Runs the tests in a container that reaches no network, reads the
// project and writes nothing back, and is given no secret.
test(): String within access.Hermetic & access.ReadOnlySource & access.NoSecrets =
  $[tools.node.env(base_access = "ro", egress = [])] npm test

// Installs dependencies from npm's registry, and nowhere else.
deps(): String within access.Sandboxed & access.NpmRegistry =
  $[tools.node.env(egress = access.npm_registry)] npm ci
```

Requires Lask 0.21.0 or later. It has no dependencies of its own.

## Install

```text
lask deps add access --git https://github.com/lask-task-runner/lask-module-access --rev <rev>
```

## Joining constraints

`&` joins constraints as a **conjunction**: what a task does must be within every term (lask spec 5). Each constraint here bounds one thing, so a task names the ones it needs: `access.Sandboxed & access.NpmRegistry & access.ReadOnlySource`.

A service's constraint is a list of the only destinations allowed, so two services joined with `&` allow only what both lists share, which is nothing. A task that reaches two services writes one constraint that lists both:

```lask
access Release = { outbound: ["registry.npmjs.org:443", "api.github.com:443", "uploads.github.com:443"] }
```

The value of a service is an `Array<String>`, so two of them join with `concat_array` for `egress`: `egress = concat_array(access.npm_registry, access.github_api)`.

## Catalog

### Isolation

| Constraint | Allows | Example |
|---|---|---|
| `Contained` | commands in containers only, never on the host (`#local`) | |
| `NoCommands` | no command at all: what it covers only computes | |
| `ReadOnlySource` | the project directory read, never written | `base_access = "ro"` |
| `NoSource` | the project directory not mounted | `base_access = "none"` |
| `NoVolumes` | no host directory or named volume, a cache included | no `cache_dir` |
| `Unexposed` | no published port | |
| `LoopbackOnly` | ports published on `127.0.0.1` and `::1` only | `publish: ["127.0.0.1:8080:80"]` |
| `Offline` | no network | `egress = []`, `network = "none"` |
| `NoSecrets` | no secret given to a command | |
| `Sandboxed` | `Contained & NoVolumes & Unexposed`: the network and secrets left to the task | |
| `Hermetic` | `Sandboxed & Offline`: the result depends only on the project and the image | |

A constraint on files, volumes, the network or ports already excludes the host, since `#local` reaches all of them; `lask check` advises when `Contained` adds nothing (`W-WITHIN-REDUNDANT`).

### Services

Each is a constraint and a value with the same destinations.

| Constraint | Value | Destinations |
|---|---|---|
| `NpmRegistry` | `npm_registry` | `registry.npmjs.org:443` |
| `PyPI` | `pypi` | `pypi.org:443`, `files.pythonhosted.org:443` |
| `GoProxy` | `go_proxy` | `proxy.golang.org:443`, `sum.golang.org:443` |
| `MavenCentral` | `maven_central` | `repo.maven.apache.org:443` (Maven, and Gradle's `mavenCentral()`) |
| `CratesIo` | `crates_io` | `index.crates.io:443`, `static.crates.io:443` |
| `RubyGems` | `rubygems` | `rubygems.org:443` |
| `NuGet` | `nuget` | `api.nuget.org:443` |
| `GitHub` | `github` | `github.com:443`, `api.github.com:443`, `uploads.github.com:443`, `codeload.github.com:443`, `*.githubusercontent.com:443` |
| `GitHubApi` | `github_api` | `api.github.com:443`, `uploads.github.com:443` (`gh release create` and `upload`) |
| `GrypeDb` | `grype_db` | `grype.anchore.io:443` (`grype db update`) |
| `TrivyDb` | `trivy_db` | `mirror.gcr.io:443` (`trivy --download-db-only`) |
| `AwsApis` | `aws_apis` | `*.amazonaws.com:443` |
| `GoogleApis` | `google_apis` | `*.googleapis.com:443` |

Every list was checked by [test/live.lask](test/live.lask): each service's own client — npm, pip, go, mvn, cargo, gem and bundle, dotnet, git and curl, grype, trivy, the AWS CLI — fetched something in a container given that list and nothing else. Each destination was also taken out of its list once, to see the client fail without it. The exception is `uploads.github.com`, which only an upload with a token reaches. A service that moves its downloads to another host breaks its check: the client fails, and Lask logs `egress denied: <host>:<port>`.

## Testing

```text
sh scripts/test.sh                        # lask check of the module and test/consistency.lask; each case of test/exceeds.lask refused
lask sync --module test/live.lask         # the images of the live checks
lask eval --module test/live.lask all     # each service through its list alone; needs Docker and the network
```

`test/consistency.lask` shows each value is within the constraint of its service, and `test/exceeds.lask` that each constraint refuses what it should.
