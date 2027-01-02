# Changelog

## [0.20.1](https://github.com/mmogr/ggchat/compare/v0.20.0...v0.20.1) (2027-01-02)


### What the app stopped getting wrong

* **chat:** the status pill stays on one line and the model name gives way ([#344](https://github.com/mmogr/ggchat/issues/344)) ([384e3a6](https://github.com/mmogr/ggchat/commit/384e3a679c4bb46b1dcae2d52589aea2db601bdc))

## [0.20.0](https://github.com/mmogr/ggchat/compare/v0.19.2...v0.20.0) (2026-12-07)


### What the app now does

* **chat:** a live reply shows what the model is thinking, in one line, and for how long ([#330](https://github.com/mmogr/ggchat/issues/330)) ([3280811](https://github.com/mmogr/ggchat/commit/32808114c34e5d3b4b8faa50070b44b97e5d7acc))
* **chat:** a live reply's thinking can be wrapped up from the phone, and a wrapped-up reply says so ([#332](https://github.com/mmogr/ggchat/issues/332)) ([4753da7](https://github.com/mmogr/ggchat/commit/4753da7fdcad82872b6020c537defd98c70f5eea))
* **chat:** a live reply's tool rows say whether each call runs, is done, with how long it took, or failed ([#328](https://github.com/mmogr/ggchat/issues/328)) ([04cadea](https://github.com/mmogr/ggchat/commit/04cadea8c1f67307cd0612f215f2cec5bbd0e3d4))
* **scripts:** a take of gglib takes its recorded files, and CI holds every copy to gglib ([#333](https://github.com/mmogr/ggchat/issues/333)) ([2f3dc64](https://github.com/mmogr/ggchat/commit/2f3dc64fbe335b276647601a274084a3df53f27c))


### What the app stopped getting wrong

* **chat:** the open model list fills its glass, and is no taller than what it holds ([#340](https://github.com/mmogr/ggchat/issues/340)) ([#341](https://github.com/mmogr/ggchat/issues/341)) ([c62bace](https://github.com/mmogr/ggchat/commit/c62baced6e34d9e31565daf2f95bcf6dbd5f49b0))

## [0.19.2](https://github.com/mmogr/ggchat/compare/v0.19.1...v0.19.2) (2026-11-23)


### What the app stopped getting wrong

* **deps:** the app ships gglib 0.39.1 and modelpipe-ffi 0.4.6 ([#323](https://github.com/mmogr/ggchat/issues/323)) ([864254c](https://github.com/mmogr/ggchat/commit/864254cffe69827eea8db2ea7810732aed600c8d))

## [0.19.1](https://github.com/mmogr/ggchat/compare/v0.19.0...v0.19.1) (2026-11-13)


### What the app stopped getting wrong

* **core:** a run that waits for an agent slot says so, and one that gives up says to try again ([#311](https://github.com/mmogr/ggchat/issues/311)) ([2f9c604](https://github.com/mmogr/ggchat/commit/2f9c6044f43cf88e4b1729c79d74b0a736a95dc7))
* **core:** a variant is marked as on this iPhone by the label its download asked for ([#314](https://github.com/mmogr/ggchat/issues/314)) ([03c9583](https://github.com/mmogr/ggchat/commit/03c9583ba0cade252ce0fd9215475a493504fd93))

## [0.19.0](https://github.com/mmogr/ggchat/compare/v0.18.0...v0.19.0) (2026-11-12)


### ⚠ BREAKING CHANGES

* **core:** ggchat needs gglib 0.35.0 or later on the desktop, and asks for gglib's own routes under /v1/gglib. A paired Mac on an older gglib says it needs updating and has no chats, runs, drawing or status pane until it is; replies to it go through /v1/chat/completions. A gglib reached by address that is older than 0.35.0 is treated as a plain OpenAI-compatible server: no progress, Thinking switch, runs or status pane. Update ggchat on the laptop and the phone before updating gglib on the Mac.

### What the app now does

* **core:** gglib's own routes under /v1/gglib, and what a gglib serves read from its model list ([#309](https://github.com/mmogr/ggchat/issues/309)) ([1a85e1d](https://github.com/mmogr/ggchat/commit/1a85e1d86bd35bf0147804483fde7ef411a40d2c))

## [0.18.0](https://github.com/mmogr/ggchat/compare/v0.17.0...v0.18.0) (2026-11-10)


### ⚠ BREAKING CHANGES

* **local:** a chat on This iPhone, or This iPhone's default, saved by a model's name before this asks for a model again; its context ring comes back with its next reply.

### What the app now does

* **chat:** a chat's menu deletes it, and the list searches ([#298](https://github.com/mmogr/ggchat/issues/298)) ([bb33761](https://github.com/mmogr/ggchat/commit/bb337610473173d15e16060cea8316b5cccd04aa))
* **chat:** a long-pressed message lifts as a card of its opening ([#294](https://github.com/mmogr/ggchat/issues/294)) ([b46bbfe](https://github.com/mmogr/ggchat/commit/b46bbfefe074e21b16db37d3df3b9d835227bfc1))
* **composer:** the context ring's counts open in a bubble, and its figure always shows ([#295](https://github.com/mmogr/ggchat/issues/295)) ([0fa1647](https://github.com/mmogr/ggchat/commit/0fa16475727125e21c22bf103b3e3fdb675a6475))
* **duo:** an upright open Duo keeps the chat's controls in its panel ([#293](https://github.com/mmogr/ggchat/issues/293)) ([49f0cfc](https://github.com/mmogr/ggchat/commit/49f0cfca4c29017b5bc194f7c16ce5d0884dc366))
* **duo:** Find a model… opens the browser in the chat's column on an open Duo ([#302](https://github.com/mmogr/ggchat/issues/302)) ([3947f9c](https://github.com/mmogr/ggchat/commit/3947f9c0a0dc0161df712f038c0f07583cd9ea60))
* **duo:** Providers and Settings open in the chat's column on an open Duo ([#299](https://github.com/mmogr/ggchat/issues/299)) ([e05ad62](https://github.com/mmogr/ggchat/commit/e05ad625ed3dce8ea022242eb63b3d1c935bccab))


### What the app stopped getting wrong

* **chat:** the list keeps at most one untouched conversation ([#296](https://github.com/mmogr/ggchat/issues/296)) ([154b681](https://github.com/mmogr/ggchat/commit/154b681a45fd0e751cf33bafce27836c28c86a94))
* **ci:** every commit on main gets a CI run of its own ([#307](https://github.com/mmogr/ggchat/issues/307)) ([e53d545](https://github.com/mmogr/ggchat/commit/e53d5454028f3baed7d4079aede428601dd669e9))
* **ci:** the package caches keep no SwiftPM clones ([#306](https://github.com/mmogr/ggchat/issues/306)) ([25383f7](https://github.com/mmogr/ggchat/commit/25383f77c5c60e6af9561464bcec18e75d55adb0))
* **launch:** the window draws before the store opens ([#300](https://github.com/mmogr/ggchat/issues/300)) ([e113a25](https://github.com/mmogr/ggchat/commit/e113a254bf9db9a30932cc84a0c278d02d5d73b6)), closes [#59](https://github.com/mmogr/ggchat/issues/59)
* **local:** This iPhone runs gglib 0.31.0 and tells two quants of one model apart ([#292](https://github.com/mmogr/ggchat/issues/292)) ([d3a362c](https://github.com/mmogr/ggchat/commit/d3a362c3d2d05a4f9993fbea501f99bb50ebe68e))
* **ui:** the sidebar's notes are footers, and say less ([#297](https://github.com/mmogr/ggchat/issues/297)) ([c3d43f2](https://github.com/mmogr/ggchat/commit/c3d43f2a1e14bf894ce7b468118bd610e379a471))

## [0.17.0](https://github.com/mmogr/ggchat/compare/v0.16.0...v0.17.0) (2026-11-09)


### What the app now does

* **composer:** a tap outside the open model list closes it ([#287](https://github.com/mmogr/ggchat/issues/287)) ([1027dd4](https://github.com/mmogr/ggchat/commit/1027dd46f8cf959df1f6ceddb6a985c6c9bdd090))
* **core:** a gglib model in the list carries its id, and its key is what a chat names it by ([cba6940](https://github.com/mmogr/ggchat/commit/cba694030958718ca6634b29675b0a394076548f))
* **core:** a waiting reply says the daemon's sentence ([#291](https://github.com/mmogr/ggchat/issues/291)) ([e480c10](https://github.com/mmogr/ggchat/commit/e480c103f581e8be298745b243f2a60fb618264f))
* **core:** the phone says gglib's words for loading, loaded and away ([#290](https://github.com/mmogr/ggchat/issues/290)) ([b742038](https://github.com/mmogr/ggchat/commit/b742038cfcd42cb93c405433a116d3b40ee36057))


### What the app stopped getting wrong

* **duo:** a flat Duo on its side keeps the list beside the chat at three eighths ([#289](https://github.com/mmogr/ggchat/issues/289)) ([785c559](https://github.com/mmogr/ggchat/commit/785c559351004a5b3a3f60a2b3a492b4b439442f))
* **hub:** a Mac's chat finds its model in the list by id ([b4dd753](https://github.com/mmogr/ggchat/commit/b4dd7535cd1b9aa58f3234dbe4a905e36ccf3ddf))
* **models:** a chat on a gglib Mac knows its model by id, so a rename on the Mac breaks nothing ([36dbd7c](https://github.com/mmogr/ggchat/commit/36dbd7c72acfee2d26b9f2cab9dad7f06a34de0c))
* **models:** a gglib chat stores and sends its model's id, so a rename changes only the name shown ([4676b91](https://github.com/mmogr/ggchat/commit/4676b9172ebe895818ed4fe4052c27e3c33ba2ce))
* **models:** a gglib chat whose model is no longer listed runs on the default, which is always a listed model ([c4fd560](https://github.com/mmogr/ggchat/commit/c4fd5600c85d1253d1e844fc859f96aa0c24a274))
* **providers:** a gglib provider moved to another machine forgets its chats' models and its default ([304f94e](https://github.com/mmogr/ggchat/commit/304f94e676e42dcb7c1c59ba41de43c69cd40267))
* **ui:** the unused-code scan keeps a Mac's chat's model name, read only on iOS ([#288](https://github.com/mmogr/ggchat/issues/288)) ([9085b8b](https://github.com/mmogr/ggchat/commit/9085b8b5d723dacb3108803d1db04f1ddbbc5482))


### Documentation

* a chat and a Mac's chat find their gglib model by its id, which a rename keeps ([830325a](https://github.com/mmogr/ggchat/commit/830325a41d0cb72b935700ed5f52e0b34b6cea36))

## [0.16.0](https://github.com/mmogr/ggchat/compare/v0.15.0...v0.16.0) (2026-11-07)


### What the app now does

* **markdown:** math in a reply is drawn as math ([#280](https://github.com/mmogr/ggchat/issues/280)) ([54b9287](https://github.com/mmogr/ggchat/commit/54b92879c69413206f32ef7f6a76efd7fd525f2a))


### What the app stopped getting wrong

* **tests:** the pipe tests wait on a clock, not on a count of yields ([#283](https://github.com/mmogr/ggchat/issues/283)) ([97bfbc6](https://github.com/mmogr/ggchat/commit/97bfbc66ed3772ffd3620613ee45d72594d89cc8))

## [0.15.0](https://github.com/mmogr/ggchat/compare/v0.14.0...v0.15.0) (2026-11-02)


### What the app now does

* **chat:** a chat kept here can be renamed, from the list or its title ([#275](https://github.com/mmogr/ggchat/issues/275)) ([017c3d7](https://github.com/mmogr/ggchat/commit/017c3d77232e1a298cd1766a7d19539030703df5))
* **chat:** a prompt being read is a bar, on a Mac's own chat too ([#273](https://github.com/mmogr/ggchat/issues/273)) ([56aac2d](https://github.com/mmogr/ggchat/commit/56aac2df6bedb8e729b198c97bfe4f4415a3e089))
* **images:** name FLUX 3 Klein and FLUX.2 klein ([#279](https://github.com/mmogr/ggchat/issues/279)) ([7fa9d57](https://github.com/mmogr/ggchat/commit/7fa9d5742cc778a32d8019a2f484ec386b29ee2f))


### What the app stopped getting wrong

* **chat:** the model list is sized from the chat's room, and opening it puts the keyboard away ([#277](https://github.com/mmogr/ggchat/issues/277)) ([#278](https://github.com/mmogr/ggchat/issues/278)) ([316c7fb](https://github.com/mmogr/ggchat/commit/316c7fbdc6978cd31db688b234a2ec030d89f10c))
* **hub:** a run with tools, and a Mac's own chat, pass on how much of the prompt has been read ([#272](https://github.com/mmogr/ggchat/issues/272)) ([194ab2b](https://github.com/mmogr/ggchat/commit/194ab2b9521fee9adfc4eedcfa67f70c294d9bde))

## [0.14.0](https://github.com/mmogr/ggchat/compare/v0.13.0...v0.14.0) (2026-10-31)


### ⚠ BREAKING CHANGES

* **chat:** a drawn picture is shown to the model when the same reply also searched ([#258](https://github.com/mmogr/ggchat/issues/258))

### What the app now does

* **app:** the macOS build asks for the increased memory limit too, as the iOS build does ([#251](https://github.com/mmogr/ggchat/issues/251)) ([816904c](https://github.com/mmogr/ggchat/commit/816904c155a5023e2a14bbd0f6b3673d711577c7))
* **local:** a model on this iPhone is removed from a menu on its row or with Edit, after asking ([#261](https://github.com/mmogr/ggchat/issues/261)) ([ade2749](https://github.com/mmogr/ggchat/commit/ade27491511b6f6def3c4aba1cacfd7006f0a210)), closes [#260](https://github.com/mmogr/ggchat/issues/260)


### What the app stopped getting wrong

* **app:** the macOS build signs ad hoc again, without the iOS memory-limit entitlement ([#257](https://github.com/mmogr/ggchat/issues/257)) ([6bff0ba](https://github.com/mmogr/ggchat/commit/6bff0babac528aa3f4d6a42d538f1f98b7503078))
* **chat:** a drawn picture is shown to the model when the same reply also searched ([#258](https://github.com/mmogr/ggchat/issues/258)) ([ae3a1e9](https://github.com/mmogr/ggchat/commit/ae3a1e983e15978510511c0c34a0641f5ec8c07f))
* **ci:** a gate that cannot read a file fails rather than saying ok ([#254](https://github.com/mmogr/ggchat/issues/254)) ([f65ad84](https://github.com/mmogr/ggchat/commit/f65ad84ee23f7a1031816f0841e7c858e74ca8d1))
* **ci:** the size gate counts code, not comments and blank lines ([#253](https://github.com/mmogr/ggchat/issues/253)) ([9a7b9cf](https://github.com/mmogr/ggchat/commit/9a7b9cf62b125a076d49456ee30030a373d475f9))
* **docs:** the removal docs name the internal send check as code, not a link DocC cannot resolve ([#270](https://github.com/mmogr/ggchat/issues/270)) ([10c4850](https://github.com/mmogr/ggchat/commit/10c485052be4ffcbbc1254a78644ba58c2c5e70d))
* **providers:** removing a provider forgets its models, probes and opening chats ([#263](https://github.com/mmogr/ggchat/issues/263)) ([df80247](https://github.com/mmogr/ggchat/commit/df802472a5df306f5104be48c0b9b8dde0dee5e0))
* **runs:** a Continue of a reply that only thought is put again as a Continue ([#255](https://github.com/mmogr/ggchat/issues/255)) ([942914b](https://github.com/mmogr/ggchat/commit/942914b1d9c1b3764f44816f0fcbd52670b3cee1))
* **store:** a chat holding a message this build cannot read is left out, not rewritten as yours ([#264](https://github.com/mmogr/ggchat/issues/264)) ([939477b](https://github.com/mmogr/ggchat/commit/939477b00e6582d9c8595ea63db7d5bebd668b26))

## [0.13.0](https://github.com/mmogr/ggchat/compare/v0.12.1...v0.13.0) (2026-10-30)


### What the app now does

* **chat:** one model list holds every provider's models, and picking one moves the chat there ([#247](https://github.com/mmogr/ggchat/issues/247)) ([b1b58f0](https://github.com/mmogr/ggchat/commit/b1b58f0324301d679c722e4fb4c4ecb2f143934a))
* **local:** a chat on This iPhone is answered by gglib's own engine, running on the phone ([#245](https://github.com/mmogr/ggchat/issues/245)) ([01c5d1d](https://github.com/mmogr/ggchat/commit/01c5d1d159587b1f53373d952f128b59ea1cbfc8))
* **local:** a model browser says whether each quantisation fits this iPhone, and why ([#235](https://github.com/mmogr/ggchat/issues/235)) ([5565b71](https://github.com/mmogr/ggchat/commit/5565b719351a12f786a177ae2505c72914aa2cc2))
* **local:** a model downloads to this iPhone, kept out of backups, and resumes when ggchat is opened again ([#238](https://github.com/mmogr/ggchat/issues/238)) ([2672dc8](https://github.com/mmogr/ggchat/commit/2672dc83af6b4616935d1757633ff607c65e95b9))
* **local:** a phone-owned provider runs on this iPhone's own engine, walked by a mock until gglib's lands ([#234](https://github.com/mmogr/ggchat/issues/234)) ([7808a22](https://github.com/mmogr/ggchat/commit/7808a2299f0b3aa2fcda8720d61e13906428c0f5))
* **local:** the model library on iOS is gglib's own, searching Hugging Face and downloading through it ([#243](https://github.com/mmogr/ggchat/issues/243)) ([a8bbe20](https://github.com/mmogr/ggchat/commit/a8bbe20f87cf5717690b69aa3e7c737d06e8acf5))
* **local:** the status pill walks the on-device model through loading, and the model is put down when ggchat leaves the foreground ([#239](https://github.com/mmogr/ggchat/issues/239)) ([1d2c80d](https://github.com/mmogr/ggchat/commit/1d2c80de8bf0749f7c73cf6a659dba8eeb277022))
* **local:** This iPhone is added from Add provider, and the model browser says more in less room ([#246](https://github.com/mmogr/ggchat/issues/246)) ([df240e0](https://github.com/mmogr/ggchat/commit/df240e0e71313a5c3f1f128d3c7cd5ea2dd85e1d))


### What the app stopped getting wrong

* **docs:** DocC finds GglibFFI by its header, so the docs build on CI's Xcode again ([#242](https://github.com/mmogr/ggchat/issues/242)) ([e445c81](https://github.com/mmogr/ggchat/commit/e445c810cc968e23e162895c76e43d4cab80b522))


### Documentation

* **licence:** ggchat is licensed AGPL-3.0-only, as gglib is ([#232](https://github.com/mmogr/ggchat/issues/232)) ([c4f59da](https://github.com/mmogr/ggchat/commit/c4f59dac69e50089f33b70ac8bb1482d061e77a2))
* **readme:** fresh screenshots, a Status a reader can scan, and the rest of the set ([#248](https://github.com/mmogr/ggchat/issues/248)) ([c430ba2](https://github.com/mmogr/ggchat/commit/c430ba229383f8fd79cd8055419d85732eb7c1e1))
* **readme:** seventy lines, and the rest in docs/ ([#249](https://github.com/mmogr/ggchat/issues/249)) ([0fafc23](https://github.com/mmogr/ggchat/commit/0fafc238da21bde1ec2cbf87b87a5475692d5f70))

## [0.12.1](https://github.com/mmogr/ggchat/compare/v0.12.0...v0.12.1) (2026-10-28)


### What the app stopped getting wrong

* **chat:** the next message is written while a reply runs, and sent once it ends ([#231](https://github.com/mmogr/ggchat/issues/231)) ([8a93062](https://github.com/mmogr/ggchat/commit/8a9306267ea90dad6eab82cd9e0418a066517efd))

## [0.12.0](https://github.com/mmogr/ggchat/compare/v0.11.0...v0.12.0) (2026-10-28)


### ⚠ BREAKING CHANGES

* **tools:** needs a gglib that reads `tools=none|<ids>` (ADR 0026 there); a gglib that only knows `builtin` refuses every tool run.

### What the app now does

* **tools:** each conversation picks which of the paired Mac's servers it uses, from a menu on the wrench ([#228](https://github.com/mmogr/ggchat/issues/228)) ([b871b23](https://github.com/mmogr/ggchat/commit/b871b230ab21b2f232e76cc78f92cf1fa7251f42))


### What the app stopped getting wrong

* **markdown:** math in a reply reads exactly as the model wrote it ([#230](https://github.com/mmogr/ggchat/issues/230)) ([0027b32](https://github.com/mmogr/ggchat/commit/0027b32a1eed330aefd1d5e398b8aeced49064be))

## [0.11.0](https://github.com/mmogr/ggchat/compare/v0.10.0...v0.11.0) (2026-10-25)


### What the app now does

* **chat:** a long chat offers a way back to its latest message, and a drag on the transcript puts the keyboard away ([#221](https://github.com/mmogr/ggchat/issues/221)) ([ca7b4f4](https://github.com/mmogr/ggchat/commit/ca7b4f4b3536126c165d6e2badbf2fb81c60dde5))
* **chat:** a vision model sees the drawn picture ([#211](https://github.com/mmogr/ggchat/issues/211)) ([840d35c](https://github.com/mmogr/ggchat/commit/840d35cf488fb0ffb5294ca84abb816146ba5e31))
* **duo:** a half-open iPhone Duo on its side keeps the chat on the trailing page, as on its outside screen, and the list or the chat's own panel on the leading ([#227](https://github.com/mmogr/ggchat/issues/227)) ([fbc7083](https://github.com/mmogr/ggchat/commit/fbc7083d50fb9a53a710c204ce653d97b71f5143))
* **duo:** the composer keeps off the fold of a half-open iPhone Duo ([#213](https://github.com/mmogr/ggchat/issues/213)) ([4114938](https://github.com/mmogr/ggchat/commit/411493814c3a53d5eab5fa24c8800646d3d7bc0a))
* **duo:** the conversation list stays beside the chat on a tall, wide screen such as an open iPhone Duo ([#223](https://github.com/mmogr/ggchat/issues/223)) ([ae9f86f](https://github.com/mmogr/ggchat/commit/ae9f86fbadafeffc95ed9fd7344c8115f7f7b8fa))
* **pictures:** the picture editor is arranged around the screen and its fold ([#214](https://github.com/mmogr/ggchat/issues/214)) ([ffcfda8](https://github.com/mmogr/ggchat/commit/ffcfda8cffdf4d38f208db8f721951b0800e84fe))
* **tools:** a reply shows the tools it called, and a chat can turn the Mac's tools off ([#220](https://github.com/mmogr/ggchat/issues/220)) ([8ac5239](https://github.com/mmogr/ggchat/commit/8ac5239847924501d615ba16fd14c3d2bafa6a3d))
* **tools:** every question to a paired Mac that offers tools is a chat run with them ([#215](https://github.com/mmogr/ggchat/issues/215)) ([67e7ff4](https://github.com/mmogr/ggchat/commit/67e7ff4c6d8a997fd7ccbaf184008c5838f28156))


### What the app stopped getting wrong

* **chat:** a chat a few points short of its latest is still kept there when the keyboard comes up ([#226](https://github.com/mmogr/ggchat/issues/226)) ([16c8f4c](https://github.com/mmogr/ggchat/commit/16c8f4ccaa73be074232af7962e84b2d2667c3d6))
* **duo:** the conversation list stays beside the chat on an open iPhone Duo, at Claude's proportions, and the keyboard comes up beside it ([#225](https://github.com/mmogr/ggchat/issues/225)) ([befa65c](https://github.com/mmogr/ggchat/commit/befa65c123a71565231396b352dfbd889ad87759))
* **images:** a Z-Image model reads as gglib names it ([#208](https://github.com/mmogr/ggchat/issues/208)) ([7293902](https://github.com/mmogr/ggchat/commit/72939025c2509a482cb3ea59f64149fb884ab549))
* **providers:** a new chat follows the open one ([#210](https://github.com/mmogr/ggchat/issues/210)) ([bb2c8f2](https://github.com/mmogr/ggchat/commit/bb2c8f24b856ecc37483703e964bb77aef83a145))
* **status:** one failed probe is not an answer ([#209](https://github.com/mmogr/ggchat/issues/209)) ([aa903b9](https://github.com/mmogr/ggchat/commit/aa903b95da88a7ff79a08ac8002e27067c1459e2))
* **tests:** a form is scrolled from above the keyboard's suggestion bar ([#224](https://github.com/mmogr/ggchat/issues/224)) ([38d5f84](https://github.com/mmogr/ggchat/commit/38d5f84c3bdd8ee0b1c154f588855b94ddcf77f0)), closes [#222](https://github.com/mmogr/ggchat/issues/222)

## [0.10.0](https://github.com/mmogr/ggchat/compare/v0.9.0...v0.10.0) (2026-10-19)


### What the app now does

* **app:** quick actions on the app's icon start a chat, a photo or a drawing ([#197](https://github.com/mmogr/ggchat/issues/197)) ([0ccd28b](https://github.com/mmogr/ggchat/commit/0ccd28be209a55a616adb96724e61c1d4ce9fff1))
* **chat:** a drawn picture is fixed or redone, and joins the chat on Keep ([#193](https://github.com/mmogr/ggchat/issues/193)) ([421f59f](https://github.com/mmogr/ggchat/commit/421f59ffe0c60d7f7d5b8fab38108f57bc5dece2))
* **chat:** a message can be sent in one chat while another is still replying ([#206](https://github.com/mmogr/ggchat/issues/206)) ([2d591b0](https://github.com/mmogr/ggchat/commit/2d591b04b8087acf9cf3e6723bbbba7f5c549606)), closes [#205](https://github.com/mmogr/ggchat/issues/205)
* **chat:** a picture opened whole is zoomed, shared and saved to Photos ([#195](https://github.com/mmogr/ggchat/issues/195)) ([099e654](https://github.com/mmogr/ggchat/commit/099e65497e0e6e1493bf253e0676be9edaf05600))
* **chat:** Draw asks which image model where a Mac has no default ([#192](https://github.com/mmogr/ggchat/issues/192)) ([d13592c](https://github.com/mmogr/ggchat/commit/d13592c39be3833924da4e4c0636e75bbe8918e9))
* **chat:** Paste Image is a row of the add-image menu ([#199](https://github.com/mmogr/ggchat/issues/199)) ([a4b866e](https://github.com/mmogr/ggchat/commit/a4b866e026e543911407cf32adc8c89deb467169))
* **chat:** the add-image button can take a photo ([#196](https://github.com/mmogr/ggchat/issues/196)) ([05c4568](https://github.com/mmogr/ggchat/commit/05c4568f26e3eb1ca0bfe385f39a7f7b779ad4e7))
* **ui:** both composers' field has a row of its own, with the controls in a toolbar under it ([#202](https://github.com/mmogr/ggchat/issues/202)) ([80d4103](https://github.com/mmogr/ggchat/commit/80d41038c24ed0142ff1f7735f41d83791a7296c))
* **ui:** the image model is chosen on the "Drawing with" line, not by holding Draw ([#203](https://github.com/mmogr/ggchat/issues/203)) ([ddef377](https://github.com/mmogr/ggchat/commit/ddef37700aaf5357315312aff5758e194efb7326))

## [0.9.0](https://github.com/mmogr/ggchat/compare/v0.8.0...v0.9.0) (2026-10-11)


### What the app now does

* **chat:** a change that would rewrite a saved reply opens a new branch of the conversation ([#179](https://github.com/mmogr/ggchat/issues/179)) ([3cabcfc](https://github.com/mmogr/ggchat/commit/3cabcfcedf04df5dbb2036d509cf80346164edeb))
* **chat:** any message can be edited from its menu, and a conversation shows its branches where they part ([#180](https://github.com/mmogr/ggchat/issues/180)) ([551bb58](https://github.com/mmogr/ggchat/commit/551bb58b1b03363482f64b7246e9eb50e2068c9b))
* **chat:** the rules that branch a chat are gglib's, held to its recorded cases ([#178](https://github.com/mmogr/ggchat/issues/178)) ([8283051](https://github.com/mmogr/ggchat/commit/8283051bfd657339ff874ad6d398b3ec4f0e2c42))
* **hub:** a Draw button, and a picture coming into focus as the Mac draws it ([#184](https://github.com/mmogr/ggchat/issues/184)) ([cdf83ca](https://github.com/mmogr/ggchat/commit/cdf83cad8e5d8b5108223c328101948d681980dc))
* **hub:** a Mac chat shows the images its tools made ([#177](https://github.com/mmogr/ggchat/issues/177)) ([25ed666](https://github.com/mmogr/ggchat/commit/25ed666f21f036884e5b7d763128c5653c8acc3a))
* **hub:** a Mac's chat can be edited, regenerated and branched from this phone ([#181](https://github.com/mmogr/ggchat/issues/181)) ([68230da](https://github.com/mmogr/ggchat/commit/68230da2cf70d0cc4ed46eb4b7b526d2ec5e3356))
* **hub:** Draw picks the image model, and a chat keeps its choice ([#187](https://github.com/mmogr/ggchat/issues/187)) ([7d2e4fe](https://github.com/mmogr/ggchat/commit/7d2e4fecb671491e933c47beac45e358feabd24c))


### What the app stopped getting wrong

* **chat:** a conversation kept here remembers how its picture was made ([#189](https://github.com/mmogr/ggchat/issues/189)) ([26a325e](https://github.com/mmogr/ggchat/commit/26a325eb6893155a22b4d2c009a4c66dc86523f8))
* **chat:** Draw can be pressed again for a second message ([#186](https://github.com/mmogr/ggchat/issues/186)) ([6174843](https://github.com/mmogr/ggchat/commit/61748431a42402b0c7d8fa688b89981ace5086a0))

## [0.8.0](https://github.com/mmogr/ggchat/compare/v0.7.0...v0.8.0) (2026-10-05)


### What the app now does

* **chat:** a conversation can turn a model's thinking off ([#173](https://github.com/mmogr/ggchat/issues/173)) ([6153c24](https://github.com/mmogr/ggchat/commit/6153c2426f06460bbb961a4753b6de90786e4f35))
* **chat:** a ring shows how much of the model's context a conversation uses ([#171](https://github.com/mmogr/ggchat/issues/171)) ([98d0cd3](https://github.com/mmogr/ggchat/commit/98d0cd38b3780fc6f7faa7a792e8b0025bd036d4))

## [0.7.0](https://github.com/mmogr/ggchat/compare/v0.6.0...v0.7.0) (2026-10-04)


### What the app now does

* **chat:** a message carries images ([#167](https://github.com/mmogr/ggchat/issues/167)) ([5bae572](https://github.com/mmogr/ggchat/commit/5bae572ac2e4a310d3616a7e2ec45ef4dd3cb656))
* **hub:** a turn to the Mac carries images ([#168](https://github.com/mmogr/ggchat/issues/168)) ([a5bb562](https://github.com/mmogr/ggchat/commit/a5bb562d800e4822d6b74a5d8d68167aeab5c595))

## [0.6.0](https://github.com/mmogr/ggchat/compare/v0.5.0...v0.6.0) (2026-10-02)


### What the app now does

* **ui:** Settings says the day this build stops opening ([#160](https://github.com/mmogr/ggchat/issues/160)) ([b58b635](https://github.com/mmogr/ggchat/commit/b58b63560e8c7be8e29aede508e1f4aab77bec93))


### What the app stopped getting wrong

* **ui:** a Keychain that will not read is no longer called a missing ticket, and coming back dials every pipe at once ([#161](https://github.com/mmogr/ggchat/issues/161)) ([84938b8](https://github.com/mmogr/ggchat/commit/84938b82096980285e2b95d8b7178fa70c046300))
* **ui:** a line break inside a paragraph reads as a space, and punctuation reads as typed ([#163](https://github.com/mmogr/ggchat/issues/163)) ([9b00071](https://github.com/mmogr/ggchat/commit/9b00071672f90b45383deaccaaee3ef50c49a69d))
* **ui:** a markdown table is drawn as a table, and a streaming reply parses again only what a token can change ([#162](https://github.com/mmogr/ggchat/issues/162)) ([d97e57e](https://github.com/mmogr/ggchat/commit/d97e57e1740b64a12a03fb4308c5b490cd06d2d0))
* **ui:** Settings no longer shows the readings the ADRs struck ([#158](https://github.com/mmogr/ggchat/issues/158)) ([0152426](https://github.com/mmogr/ggchat/commit/015242674fe6c1e0bc6e5857e84785e92ed1c397))

## [0.5.0](https://github.com/mmogr/ggchat/compare/v0.4.0...v0.5.0) (2026-10-01)


### What the app now does

* **chat:** a long prompt is waited for, and the reply shows how much of it has been read ([#148](https://github.com/mmogr/ggchat/issues/148)) ([7b2017e](https://github.com/mmogr/ggchat/commit/7b2017e548ff073fc82b051826e25ccf74a8fd71))
* **hub:** a Mac chat carries on from the phone ([#154](https://github.com/mmogr/ggchat/issues/154)) ([6ac2963](https://github.com/mmogr/ggchat/commit/6ac296304fc9310ad0ac1cb02ff5bc7a21f3e4dc))
* **hub:** Mac rows show a time, and a lost send goes out again ([#156](https://github.com/mmogr/ggchat/issues/156)) ([040b6dc](https://github.com/mmogr/ggchat/commit/040b6dc4c4f3b9892707fba6ec47aa089ceee19c))
* **hub:** the list shows the Mac's chats ([#153](https://github.com/mmogr/ggchat/issues/153)) ([38f66f8](https://github.com/mmogr/ggchat/commit/38f66f8fba2f74815a5d6f58565d573825e0b7f5))
* **runs:** a reply to gglib survives the lock ([#151](https://github.com/mmogr/ggchat/issues/151)) ([8163eeb](https://github.com/mmogr/ggchat/commit/8163eeb32a32d7b3d183693eb942ad98e54253aa))
* **ui:** a send waits for the pipe it needs ([#150](https://github.com/mmogr/ggchat/issues/150)) ([325a9fb](https://github.com/mmogr/ggchat/commit/325a9fbd25bf7192f21c2ea121ef5797e4062e70))
* **ui:** a silent machine is named with when it was last heard ([#149](https://github.com/mmogr/ggchat/issues/149)) ([1839dff](https://github.com/mmogr/ggchat/commit/1839dff863999927a833022be1d950f81649dcc8))
* **ui:** the list says which replies are being written and which are new ([#152](https://github.com/mmogr/ggchat/issues/152)) ([17ed614](https://github.com/mmogr/ggchat/commit/17ed614427e0052bf691a0755b84dd6435c85218))


### What the app stopped getting wrong

* **core:** a chunk the app cannot read is skipped, and the reply carries on ([#146](https://github.com/mmogr/ggchat/issues/146)) ([8d46214](https://github.com/mmogr/ggchat/commit/8d46214d3e2276a5bb5e43da9c1d88fc34ea092f))
* **ui:** conversations are kept in a folder of their own, marked out of the backup ([#147](https://github.com/mmogr/ggchat/issues/147)) ([9c06094](https://github.com/mmogr/ggchat/commit/9c060940dd07b8b0245b8a719f123b9be5927c5a))
* **ui:** the phone's words match the Mac's ([#155](https://github.com/mmogr/ggchat/issues/155)) ([d264042](https://github.com/mmogr/ggchat/commit/d264042ddde6569359dfb958cd617c32457a3562))


### What got faster

* **ui:** saving or deleting a provider or conversation fetches that one row by its key ([#143](https://github.com/mmogr/ggchat/issues/143)) ([3b474d9](https://github.com/mmogr/ggchat/commit/3b474d9a7e23343e5699aa0303c146b2e671d189))


### Documentation

* **core:** the error vocabulary says gglib's own route wrote invalid_pairing_code only from v0.16.0 to v0.18.x ([#135](https://github.com/mmogr/ggchat/issues/135)) ([7a7c474](https://github.com/mmogr/ggchat/commit/7a7c4742302d806148843ad2a2d3b025ac38f7f8))

## [0.4.0](https://github.com/mmogr/ggchat/compare/v0.3.4...v0.4.0) (2026-09-23)


### ⚠ BREAKING CHANGES

* **pipe:** the boundary names the key file, and a pairing refusal carries its status ([#132](https://github.com/mmogr/ggchat/issues/132))

### What the app now does

* **chat:** a conversation carries a system prompt, sent ahead of every request ([#134](https://github.com/mmogr/ggchat/issues/134)) ([68557c1](https://github.com/mmogr/ggchat/commit/68557c1e53fe375b6096d8a36397fc7654a28d57))
* **pipe:** the boundary names the key file, and a pairing refusal carries its status ([#132](https://github.com/mmogr/ggchat/issues/132)) ([e44bb8f](https://github.com/mmogr/ggchat/commit/e44bb8ff21bcfef334048a81d472ad7ed3c06d16))

## [0.3.4](https://github.com/mmogr/ggchat/compare/v0.3.3...v0.3.4) (2026-09-20)


### Documentation

* **pipe:** the 502 in the dial's gap is written by this device, not by the far edge ([#130](https://github.com/mmogr/ggchat/issues/130)) ([18678dd](https://github.com/mmogr/ggchat/commit/18678ddddadb0cb83da0f708092cebae0f29a8c5))

## [0.3.3](https://github.com/mmogr/ggchat/compare/v0.3.2...v0.3.3) (2026-09-19)


### What the app stopped getting wrong

* **ui:** a pipe lists its models once it is up, whatever SwiftUI does to the view that opened it ([#127](https://github.com/mmogr/ggchat/issues/127)) ([46b0800](https://github.com/mmogr/ggchat/commit/46b080062a641c0c038d692e405bc3a6ab034d3e))

## [0.3.2](https://github.com/mmogr/ggchat/compare/v0.3.1...v0.3.2) (2026-09-19)


### What the app stopped getting wrong

* **pipe:** a key and a read ticket print redacted when the value holding them is interpolated, reflected or dumped ([#116](https://github.com/mmogr/ggchat/issues/116)) ([03fd220](https://github.com/mmogr/ggchat/commit/03fd220a4759063f160b207b5c4a4c7e86a81104))
* **pipe:** pairing with a desktop on gglib 0.18 says to update it, and that the code is spent ([#123](https://github.com/mmogr/ggchat/issues/123)) ([bcbca59](https://github.com/mmogr/ggchat/commit/bcbca596a9914d2552a73fc724fe051e806e1dad))


### Documentation

* **pipe:** a secret stays out of what the value prints, in the four redacting types' docs ([#124](https://github.com/mmogr/ggchat/issues/124)) ([56d3e29](https://github.com/mmogr/ggchat/commit/56d3e292289d5d824552d1fdac5943c7bd786b70))
* **seam:** the seam says what this build does with a desktop still on gglib 0.18 ([#117](https://github.com/mmogr/ggchat/issues/117)) ([485637e](https://github.com/mmogr/ggchat/commit/485637ec110562bdec15e6e6db9ac9d950c6e118))

## [0.3.1](https://github.com/mmogr/ggchat/compare/v0.3.0...v0.3.1) (2026-09-17)


### What the app now does

* **pipe:** a device keeps one endpoint key per machine, so the far side sees the same device every time ([#104](https://github.com/mmogr/ggchat/issues/104)) ([97ed69c](https://github.com/mmogr/ggchat/commit/97ed69cc630a535d92a69ea99ccb406e403a2b2d))


### What the app stopped getting wrong

* **pipe:** a pairing that cannot be stored hangs up the pipe its code was spent over ([#105](https://github.com/mmogr/ggchat/issues/105)) ([26afb03](https://github.com/mmogr/ggchat/commit/26afb03a689215c15810d1fc4894564fefda5a34))


### Documentation

* **pipe:** keeping the pipe a code was redeemed over saves a hole punch, and no longer an identity ([#107](https://github.com/mmogr/ggchat/issues/107)) ([8e42d36](https://github.com/mmogr/ggchat/commit/8e42d36335b96b55cd8024eebecf278f365ab740))

## [0.3.0](https://github.com/mmogr/ggchat/compare/v0.2.4...v0.3.0) (2026-09-17)


### What the app now does

* **pipe:** pairing is modelpipe's own, and the pipe a device paired over is the one it keeps ([#100](https://github.com/mmogr/ggchat/issues/100)) ([e4a7148](https://github.com/mmogr/ggchat/commit/e4a7148733b102ac923824e6ef52a63017e71967))


### What the app stopped getting wrong

* **ci:** make ci reads the build where Swift 6.4 puts it, and make uitest names a simulator that exists ([#99](https://github.com/mmogr/ggchat/issues/99)) ([79607e1](https://github.com/mmogr/ggchat/commit/79607e183314aa8e49c2f2a733745fb41c6fa3ac))
* **status:** a pipe's status pane appears once the pipe is up, and a probe never raises an alert ([#93](https://github.com/mmogr/ggchat/issues/93)) ([4264fc9](https://github.com/mmogr/ggchat/commit/4264fc97b35bc33cda684786a6dc5d3b2838398a))
* **ui:** leaving and coming back take turns, so no pipe outlives a suspension and none stays down after a return ([#97](https://github.com/mmogr/ggchat/issues/97)) ([ebf4dea](https://github.com/mmogr/ggchat/commit/ebf4dea96ff1978b7d96d572695b1c18a7995f8b))

## [0.2.4](https://github.com/mmogr/ggchat/compare/v0.2.3...v0.2.4) (2026-09-13)


### What the app stopped getting wrong

* **core:** an error gglib writes into a stream ends the reply there, partial, instead of finishing it ([#81](https://github.com/mmogr/ggchat/issues/81)) ([b46f129](https://github.com/mmogr/ggchat/commit/b46f1299fa758a1c1f3cb295c8a8baea606d6049)), closes [#73](https://github.com/mmogr/ggchat/issues/73)
* **ui:** a request refused before its first token says why under the question, with Retry ([#79](https://github.com/mmogr/ggchat/issues/79)) ([7cf051d](https://github.com/mmogr/ggchat/commit/7cf051d158e6ec65e4aea0e2b802872f992f9806)), closes [#72](https://github.com/mmogr/ggchat/issues/72)

## [0.2.3](https://github.com/mmogr/ggchat/compare/v0.2.2...v0.2.3) (2026-09-12)


### What the app stopped getting wrong

* **deps:** the binding runs the modelpipe the serving side runs ([#75](https://github.com/mmogr/ggchat/issues/75)) ([4205d9d](https://github.com/mmogr/ggchat/commit/4205d9d8102923483c9696d8bc20218eab71255a))


### Documentation

* **readme:** the status paragraph says what shipped ([#67](https://github.com/mmogr/ggchat/issues/67)) ([927ccb7](https://github.com/mmogr/ggchat/commit/927ccb7ec4a5b443718c1539ff1ed08418c06243))

## [0.2.2](https://github.com/mmogr/ggchat/compare/v0.2.1...v0.2.2) (2026-09-12)


### What the app now does

* **pipe:** a device says what it is called when it pairs ([#61](https://github.com/mmogr/ggchat/issues/61)) ([50bbb5d](https://github.com/mmogr/ggchat/commit/50bbb5d465a3ca84f7ae8655a59ad22a536d52a3))
* **pipe:** a pipe is told when the network under it changes ([#65](https://github.com/mmogr/ggchat/issues/65)) ([e20dc4d](https://github.com/mmogr/ggchat/commit/e20dc4de8d0784a893d38683c4a75aed8b65a4a8))
* **pipe:** a pipe that drops says why, and shows its numbers ([#58](https://github.com/mmogr/ggchat/issues/58)) ([aabfc67](https://github.com/mmogr/ggchat/commit/aabfc6708c97a0fe48b4ce97f6170830f7dbc2b3))


### What the app stopped getting wrong

* **core:** gglib's device_not_paired says to look at the serving machine ([#63](https://github.com/mmogr/ggchat/issues/63)) ([63e39ab](https://github.com/mmogr/ggchat/commit/63e39aba3f037c75152b89faa810b0a11201cec3))
* **pipe:** pairing names the gglib commands that hand out a code ([#62](https://github.com/mmogr/ggchat/issues/62)) ([af1cf37](https://github.com/mmogr/ggchat/commit/af1cf37c4507755c11a4f624d86166a45498ef5b))


### Documentation

* **adr:** credentials are not shared between devices, and ADR 0003 says so ([#64](https://github.com/mmogr/ggchat/issues/64)) ([b5c7ee2](https://github.com/mmogr/ggchat/commit/b5c7ee20e6cfa1662613220e12a22262057e3452))
* **seam:** the seam document says what was built ([#66](https://github.com/mmogr/ggchat/issues/66)) ([a770e65](https://github.com/mmogr/ggchat/commit/a770e6546b4af87a367add0e8691087918bece51))

## [0.2.1](https://github.com/mmogr/ggchat/compare/v0.2.0...v0.2.1) (2026-09-09)


### What the app stopped getting wrong

* **app:** running from Xcode dials rather than mocks ([#57](https://github.com/mmogr/ggchat/issues/57)) ([26f2f17](https://github.com/mmogr/ggchat/commit/26f2f17a78ef1da59b49d908808f3d093964d9ee))
* **pipe:** pairing waits for the far machine before spending the code ([#55](https://github.com/mmogr/ggchat/issues/55)) ([bf564f6](https://github.com/mmogr/ggchat/commit/bf564f6f27dcd8f2df0204159ac6f6a658f4b43b))

## [0.2.0](https://github.com/mmogr/ggchat/compare/v0.1.2...v0.2.0) (2026-09-09)


### What the app now does

* **app:** ggchat has an icon of its own ([4732465](https://github.com/mmogr/ggchat/commit/47324652d7b52f6aa0fffc389a1c4cd59420fae5))
* **app:** the app signs with a real team and builds for a real device ([#54](https://github.com/mmogr/ggchat/issues/54)) ([5fed953](https://github.com/mmogr/ggchat/commit/5fed9539d0a82c8afd187240b10c222ed89af675))
* **pipe:** a release build dials a real machine ([#53](https://github.com/mmogr/ggchat/issues/53)) ([7d61811](https://github.com/mmogr/ggchat/commit/7d61811757e8574d5e9eccb1b8190b653e4cb3ca))
* **pipe:** a ticket is dialled through modelpipe, not mocked ([#51](https://github.com/mmogr/ggchat/issues/51)) ([cabfbd3](https://github.com/mmogr/ggchat/commit/cabfbd37183b4f1533514438fd8f6043fcf373e1))
* **pipe:** the app carries the binding it dials with ([71688dd](https://github.com/mmogr/ggchat/commit/71688ddeae710d1c3a0b7ff5c1dc1907016d033a))
* **pipe:** the app carries the binding it dials with ([188dc59](https://github.com/mmogr/ggchat/commit/188dc5954a5e1f41ca972b3919dbd070df00bace))


### What the app stopped getting wrong

* **pipe:** a refused dial says what was actually wrong ([#52](https://github.com/mmogr/ggchat/issues/52)) ([d1806f4](https://github.com/mmogr/ggchat/commit/d1806f4fa57d36c47cb6455724e174619488678d))

## [0.1.2](https://github.com/mmogr/ggchat/compare/v0.1.1...v0.1.2) (2026-09-07)


### What the app stopped getting wrong

* **ci:** a run on main is never cancelled by the next merge ([18743fa](https://github.com/mmogr/ggchat/commit/18743fa0b474855616763b17a18d8039979d0ff9))

## [0.1.1](https://github.com/mmogr/ggchat/compare/v0.1.0...v0.1.1) (2026-09-07)


### What the app now does

* **core:** a pairing string comes apart into a ticket and a code ([a0bde74](https://github.com/mmogr/ggchat/commit/a0bde748cdbf1aa9843b523fb41d06bcf0349f5d))
* **core:** a six-digit code is redeemed through the pipe for the machine's key ([369e3fd](https://github.com/mmogr/ggchat/commit/369e3fd00317c1f6047ba47ecb6add73405def65))
* **pairing:** a code is redeemed, not a key carried ([a199ca3](https://github.com/mmogr/ggchat/commit/a199ca3635031dcbca38842da077c046637eb39b))
* **ui:** a provider's credentials are edited in place instead of deleted and re-added ([5e5d883](https://github.com/mmogr/ggchat/commit/5e5d883a7ef73fd54619d60535d64abb50ecb370))
* **ui:** the provider form pairs with a code instead of asking for a key ([f9cfc67](https://github.com/mmogr/ggchat/commit/f9cfc67fb93b552c71c80dd7a01ba0d8718a5b29))


### What the app stopped getting wrong

* **app:** a background that cuts a reply short is counted as a mid-reply close ([b39eb59](https://github.com/mmogr/ggchat/commit/b39eb597d0c201f5e07d4286777a9a0f90481485))
* **app:** a dial that lands late hangs itself up instead of installing a pipe nobody holds ([ebf37a0](https://github.com/mmogr/ggchat/commit/ebf37a0d67999d7535948233dbd4dbd355779061))
* **app:** a provider that has left the list is not dialled ([48fe99e](https://github.com/mmogr/ggchat/commit/48fe99e6a5553298c56addc2dadd88efc496ce5b))
* **app:** a removal deletes the durable record before the credentials ([809c170](https://github.com/mmogr/ggchat/commit/809c17017deb27780be4ed7955f6ee21aaacafef))
* **app:** every close the app shows is a close it counts ([6d21586](https://github.com/mmogr/ggchat/commit/6d215860dd8aae6a72d012be00e2df8706b6d048))
* **app:** the app hangs up when it goes away and dials again when it comes back ([0915cc0](https://github.com/mmogr/ggchat/commit/0915cc01add409e6329de90b22be02e42dbc97ef))
* **app:** the app notices when it goes away ([86aa924](https://github.com/mmogr/ggchat/commit/86aa9245f073d5fee25312dc193d15a1aee5c7ab))
* **app:** the sandboxed macOS build may receive the datagrams a pipe depends on ([c6adeec](https://github.com/mmogr/ggchat/commit/c6adeec2bacadeb60039e3314c00258bce7fdf1a))
* **ci:** the badges survive a coverage run that reports no percentage ([#23](https://github.com/mmogr/ggchat/issues/23)) ([979a076](https://github.com/mmogr/ggchat/commit/979a076555574a6e9acc881c1b53d3a0c7261a58))
* **ci:** the marker parser reads a class wherever it is indented ([c3e0c2a](https://github.com/mmogr/ggchat/commit/c3e0c2a49cc03f787f5148952fed8bf33acf3009))
* **ci:** the transparency reading is taken once, not twice ([b369edb](https://github.com/mmogr/ggchat/commit/b369edb7b4f37fade0ba250a6ce885ff02fedefd))
* **core:** the mock pipe is not compiled into a shipped build ([667813d](https://github.com/mmogr/ggchat/commit/667813d21d492ad095995bff88aa3038a0d655c6))
* **core:** tickets and errors say true things ([#27](https://github.com/mmogr/ggchat/issues/27)) ([2d42c41](https://github.com/mmogr/ggchat/commit/2d42c41134c1709f22f0834607a751c1d19bfd2b))
* **ui:** an edit to a provider that has gone says so instead of saving nothing ([401174a](https://github.com/mmogr/ggchat/commit/401174a667b36666ab2e5005a3f1482da2d0891d))
* **ui:** the shipped app stops pretending to have a pipe ([b348515](https://github.com/mmogr/ggchat/commit/b348515d43adf5cf9260cb8e6196d7e68a4faa1c))
* **ui:** the status pill is a way back in every state but a dial in flight ([7c352d9](https://github.com/mmogr/ggchat/commit/7c352d9f58224ab499eb034cadd1ca617fa1cc7b))


### How it looks

* **core:** PipePairing imports nothing it does not use ([0c0c3f2](https://github.com/mmogr/ggchat/commit/0c0c3f2e298c92bcb93ab4bc0e9764a3d34d80d1))


### Documentation

* **adr,seam:** the amendments stop describing code that has since changed ([b1cb2cf](https://github.com/mmogr/ggchat/commit/b1cb2cfc1fac8c6bff88e93f16b1853f29de8d51))
* **adr:** ADR 0003 says what having no access group actually costs ([5814f5f](https://github.com/mmogr/ggchat/commit/5814f5f59d02077e35ad88462c81061984d0098c))
* **adr:** the kill criteria name readings that exist, and say what the code does instead ([a163731](https://github.com/mmogr/ggchat/commit/a16373102914e289e5440f742ae4863e9b8a3d16))
* **app:** the reason for hanging up on the way out cites only what can be sourced ([43fd5db](https://github.com/mmogr/ggchat/commit/43fd5db3969279da12b7e4f06404c5ecf86ebfcb))
* **readme,seam:** the README says a code is redeemed, not a key carried ([293cd30](https://github.com/mmogr/ggchat/commit/293cd30bc822dcf3d99b4d7660c945ac840f11a3))
* **readme:** the mid-reply line stops citing a criterion that was struck ([30d2fe4](https://github.com/mmogr/ggchat/commit/30d2fe46829d9ad747fac7bd64b76ece8a6de00a))
* **readme:** the README stops citing the struck reading as ADR 0001's ([a76cf2a](https://github.com/mmogr/ggchat/commit/a76cf2a11e4da16d0fbe436a63c5fcaf0da85f67))
* **readme:** the Status paragraph names both pipe implementations ([a4a6529](https://github.com/mmogr/ggchat/commit/a4a6529ca232d894e9f1b4bc5cc314ca6dd810fc))
* **seam:** the ffi seam stops pointing an implementer at a struck reading ([4d1d2a9](https://github.com/mmogr/ggchat/commit/4d1d2a971783017e39b99446a3c2b7a0ef936d90))
* **ui:** the Settings footer stops citing a criterion that was struck ([db16d35](https://github.com/mmogr/ggchat/commit/db16d3572d80599679144974accc50733e5cd4fa))

## 0.1.0 (2026-09-06)


### What the app now does

* **app:** the app shell opens with a sidebar and a providers sheet ([35a3982](https://github.com/mmogr/ggchat/commit/35a39825eee0c283d1de0c181d5a6eef78a17343))
* **app:** the app shell opens with a sidebar and a providers sheet ([577f487](https://github.com/mmogr/ggchat/commit/577f4873176b07677bfc36ac7c015a0076203b17))
* **chat:** the transcript streams from the mock with the composer and two pills ([2d17dca](https://github.com/mmogr/ggchat/commit/2d17dcae66df47461beac2208e9696179aee3463))
* **core:** the package builds and tests from the command line ([f392c71](https://github.com/mmogr/ggchat/commit/f392c715a811fd8fbe88780bdece805aac4dbf16))
* **core:** the package builds and tests from the command line ([25bfac7](https://github.com/mmogr/ggchat/commit/25bfac77c400d1295f0e61a6fb79902cae84de55))
* **pipe:** a ticket and token connect to the mock and the status pill walks ([4a41628](https://github.com/mmogr/ggchat/commit/4a41628f61271bbaeee5e139636a0615cba99b53))
* **provider:** a server added by URL lists models and streams ([85daa2a](https://github.com/mmogr/ggchat/commit/85daa2ac895b97d33f37112beab85695934c59e8))


### What the app stopped getting wrong

* **pipe:** a removed provider's session is shut down before it is forgotten ([272f303](https://github.com/mmogr/ggchat/commit/272f3039c15f07a8eb82b3b521fd7e13fd82bfe9))
* **release:** the first release is 0.1.0, as the README says ([e2f1552](https://github.com/mmogr/ggchat/commit/e2f155221b0414bfe7d281dbf4ceaba47fddfb12))
* **release:** the first release is 0.1.0, as the README says ([d77ca39](https://github.com/mmogr/ggchat/commit/d77ca3981b9c0a0cf23e48b57b216282e698c47d))
* **ui-tests:** going back for Settings is confirmed, like every other tap ([ddd136a](https://github.com/mmogr/ggchat/commit/ddd136a9f6ab0438d17ab5dead3663b530aa54aa))
* **ui-tests:** going back for Settings is confirmed, like every other tap ([06d1c4b](https://github.com/mmogr/ggchat/commit/06d1c4b85623de1a6df239944aab9943841bbdaf))
* **ui-tests:** the pipe tests survive a device that has never seen the app ([94c7b74](https://github.com/mmogr/ggchat/commit/94c7b74808be4da7b5f666ec636e5e7d21c5af04))
* **ui-tests:** the pipe tests survive a device that has never seen the app ([43b79d5](https://github.com/mmogr/ggchat/commit/43b79d5470c556f72eb054187514a084e8d96208))
* **ui:** a pipe provider can be added, and a credential that fails says so ([0de27c5](https://github.com/mmogr/ggchat/commit/0de27c580a0b4d4504b7d1d8ef2438f50f3f185b))
* **ui:** the app was run, and the seven things it got wrong are fixed ([faa9d69](https://github.com/mmogr/ggchat/commit/faa9d694c7d2ebfbeef403b9024752cfca1a8390))
* **ui:** the app was run, and the seven things it got wrong are fixed ([8b9f9e5](https://github.com/mmogr/ggchat/commit/8b9f9e5e485d190e4c67062bb790471904f63071))


### How it looks

* **ui:** the glass is the system's and the transcript reads at every type size ([9288c63](https://github.com/mmogr/ggchat/commit/9288c63099cb51e4092e25dee09dbfa5785ecb41))


### Documentation

* **adr:** the ffi seam is written down and the app stops here ([8d5a817](https://github.com/mmogr/ggchat/commit/8d5a817e48311b07c9667c1c143a8e30f628091d))
