# Changelog

Managed by release-please from Conventional Commit PR titles. Do not edit released sections by hand.

## [0.2.0](https://github.com/schlepdev/plugin/compare/v0.1.0...v0.2.0) (2026-12-07)


### Features

* /schlep entry skill and device sign-in that works in cloud sessions without a restart ([#21](https://github.com/schlepdev/plugin/issues/21)) ([5051110](https://github.com/schlepdev/plugin/commit/5051110d199147e04021156e947002b8c0a9c153))
* agents renew the box keep-alive lease, and the status line shows when it sleeps ([#32](https://github.com/schlepdev/plugin/issues/32)) ([f8d7859](https://github.com/schlepdev/plugin/commit/f8d7859380d77aaa1e02b96c8074253b2edf47af))
* box monitor tells Claude when setup or a task is done; read-only tools skip the prompt ([#25](https://github.com/schlepdev/plugin/issues/25)) ([68f53f1](https://github.com/schlepdev/plugin/commit/68f53f1f5ea20ff060d54ef9bbe9e962852e3eb1))
* handoff skill so low credit never stops the user's work ([#9](https://github.com/schlepdev/plugin/issues/9)) ([c53d4d6](https://github.com/schlepdev/plugin/commit/c53d4d605940b78e390eaf45b2106255c1b85d13))
* **message:** talk to schleps, SendMessage first with a mailbox fallback ([#39](https://github.com/schlepdev/plugin/issues/39)) ([82f2797](https://github.com/schlepdev/plugin/commit/82f27970db2a65d837c8874533cedfbacbde2168))
* move skill: this session's code, scratch state and conversation onto the box in one step ([#28](https://github.com/schlepdev/plugin/issues/28)) ([0c2ca01](https://github.com/schlepdev/plugin/commit/0c2ca0194852e50e657e5c3cda353c4e8cd7ec65))
* **platform:** Claude manages box lifecycle (idle sleep, stay awake, checkpoints, retention) ([9ed855a](https://github.com/schlepdev/plugin/commit/9ed855aebcc3d006d1e68b66aca75489eb99575e))
* plugin icon from the Schlep mark, plus privacy, terms and docs links ([#26](https://github.com/schlepdev/plugin/issues/26)) ([6111578](https://github.com/schlepdev/plugin/commit/61115783ae0d262a973f3eafd820982a6f0c6bd7))
* schlep-file.sh for encrypted transfers ([#14](https://github.com/schlepdev/plugin/issues/14)) ([493d55e](https://github.com/schlepdev/plugin/commit/493d55e00eb1ce59dd400270fb96c4d1d4cdee8d))
* schlep-file.sh sends parts straight to the box when the transfer gives a direct path ([#29](https://github.com/schlepdev/plugin/issues/29)) ([0556f98](https://github.com/schlepdev/plugin/commit/0556f98b01380a10de1071382c9be8a435f13874))
* schlep-file.sh uploads chunks in parallel (SCHLEP_PARALLEL, default 4) ([#27](https://github.com/schlepdev/plugin/issues/27)) ([430b320](https://github.com/schlepdev/plugin/commit/430b3207417187fb70a1fda415bc94308f840919))
* schlep.sh call prints the tool result, handles SSE and long exec; schlep.sh tools ([#22](https://github.com/schlepdev/plugin/issues/22)) ([c0fd54b](https://github.com/schlepdev/plugin/commit/c0fd54b2383b1e12701b3925d9888609ee17ee2c))
* sync skill keeps local folders and schleps in step ([#37](https://github.com/schlepdev/plugin/issues/37)) ([dd16b7b](https://github.com/schlepdev/plugin/commit/dd16b7b2899490aa1f4d1d2475e3891a5c131141))
* **sync:** monitor flags sync conflicts; Windows and macOS CI ([#38](https://github.com/schlepdev/plugin/issues/38)) ([05b81ae](https://github.com/schlepdev/plugin/commit/05b81ae5255a201c432289f60195f6bfe2684630))
* **transfer:** one-argument tickets so downloads are a single command ([#35](https://github.com/schlepdev/plugin/issues/35)) ([7f27404](https://github.com/schlepdev/plugin/commit/7f27404c268558cf5fe6c99f3506cab0235943a9))
* up reuses the local GitHub sign-in on the box and drops /login and /rc steps ([#33](https://github.com/schlepdev/plugin/issues/33)) ([779c66f](https://github.com/schlepdev/plugin/commit/779c66fe4439af5ffddcb3437a01ee6a0f2e767c))
* **up:** Connect page instead of the terminal; schleps are visible Claude sessions ([#34](https://github.com/schlepdev/plugin/issues/34)) ([7cba9fd](https://github.com/schlepdev/plugin/commit/7cba9fdcd11c18aa22f3f0e3cfb617d27dbe64d2))
* **up:** pass the box base image from .schlep.toml ([#8](https://github.com/schlepdev/plugin/issues/8)) ([33e07fd](https://github.com/schlepdev/plugin/commit/33e07fd13007182d7e6d3334175a9063b103a7d1))
* user-held key script and vault unlock in the up skill ([#5](https://github.com/schlepdev/plugin/issues/5)) ([a1e3b90](https://github.com/schlepdev/plugin/commit/a1e3b90fef8965872f9fb3cf0d01a35a97d83eeb))


### Bug Fixes

* direct uploads encrypt each part as it is sent, with no local copy of the file ([#30](https://github.com/schlepdev/plugin/issues/30)) ([2b5551b](https://github.com/schlepdev/plugin/commit/2b5551bcb9c4218b244bcf5a50ed4a1835438b0b))
* fewer first-run prompts and correct skill wording from the UX review ([#12](https://github.com/schlepdev/plugin/issues/12)) ([7b66ae1](https://github.com/schlepdev/plugin/commit/7b66ae1e2a9b5eff337248abbc2eddd3a9ce3246))
* plugin updates reach users, and uploads wait for a slow finish ([#31](https://github.com/schlepdev/plugin/issues/31)) ([08fb608](https://github.com/schlepdev/plugin/commit/08fb608d8246063e5e1d04f2117c9ea07561e3e6))
* schlep-file.sh uploads over 512 KB died with SIGPIPE (exit 141) ([#23](https://github.com/schlepdev/plugin/issues/23)) ([768ba9e](https://github.com/schlepdev/plugin/commit/768ba9eb33174b39f10795b22f9b7e397a180548))

## 0.1.0 (unreleased)

- Claude Code plugin with no local runtime: skills, a SessionStart hook and the remote MCP server at app.schlep.dev.
