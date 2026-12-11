<h1 align="center">EUVlok</h1>

<p align="center">
  <a href="https://redirect.github.com/euvlok/euvlok/actions/workflows/ci.yml">
    <img
      alt="CI status"
      src="https://img.shields.io/github/actions/workflow/status/euvlok/euvlok/ci.yml?branch=master&style=for-the-badge&label=ci&colorA=303446&colorB=a6d189"
    />
  </a>
  <a href="https://redirect.github.com/euvlok/euvlok/issues">
    <img
      alt="Open issues"
      src="https://img.shields.io/github/issues/euvlok/euvlok?style=for-the-badge&colorA=303446&colorB=ef9f76"
    />
  </a>
  <a href="LICENSE">
    <img
      alt="MIT license"
      src="https://img.shields.io/github/license/euvlok/euvlok?style=for-the-badge&colorA=303446&colorB=8caaee"
    />
  </a>
</p>

<p align="center">
  <a href="#working-on-the-configs"><kbd>Get started</kbd></a>
  &nbsp;&nbsp;
  <a href="#finding-things"><kbd>Explore the repo</kbd></a>
  &nbsp;&nbsp;
  <a href="#using-the-modules"><kbd>Use the modules</kbd></a>
</p>

---

Our NixOS, nix-darwin, and Hjem configs. We share modules and keep each
person's machine settings in [`hosts/`](hosts/). These are the configs we use,
including personal defaults and encrypted secrets.

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <h3>NixOS</h3>
      <p>Linux system configs</p>
      <a href="modules/nixos/"><kbd>Browse NixOS modules</kbd></a>
    </td>
    <td align="center" valign="top" width="33%">
      <h3>nix-darwin</h3>
      <p>macOS system configs</p>
      <a href="modules/darwin/"><kbd>Browse Darwin modules</kbd></a>
    </td>
    <td align="center" valign="top" width="33%">
      <h3>Hjem</h3>
      <p>Shells, editors, and desktop apps</p>
      <a href="modules/hjem/"><kbd>Browse home modules</kbd></a>
    </td>
  </tr>
</table>

## Working on the configs

Enter the development shell with [devenv](https://devenv.sh/):

```sh
devenv shell
```

If it asks you to trust the checkout, run `devenv allow`. To format and check:

```sh
devenv tasks run devenv:treefmt:run
devenv test
```

The configs use
[Determinate Nix](https://docs.determinate.systems/determinate-nix/). Build each
host on its matching platform:

<details>
  <summary><strong>Build a NixOS host on Linux</strong></summary>

```sh
nix build .#nixosBuilds.blind-faith
```

For Nanachi, use `nix build .#nixosBuilds.nanachi`. Its
[hardware configuration][nanachi hardware]
retains the original LUKS, filesystem, and swap UUIDs. Verify these against the
laptop before activation. Keep `system.stateVersion` at `25.05` when upgrading
the existing installation.

</details>

<details>
  <summary><strong>Build a nix-darwin host on macOS</strong></summary>

```sh
nix build .#darwinConfigurations.faputa.system
```

</details>

[nanachi hardware]: hosts/linux/bigshaq9999/nanachi/hardware-configuration.nix

## Finding things

| Path                               | What's there                               |
| ---------------------------------- | ------------------------------------------ |
| [`hosts/`](hosts/)                 | Machine configs and personal profiles      |
| [`modules/`](modules/)             | Shared NixOS, nix-darwin, and Hjem modules |
| [`flake/modules/`](flake/modules/) | Flake outputs and host definitions         |
| [`packages/`](packages/)           | Local packages and the NVIDIA driver pin   |
| [`lib/`](lib/)                     | Helpers and overlays                       |
| [`secrets/`](secrets/)             | SOPS-encrypted secrets                     |

To list hosts, owners, platforms, and CI runners:

```sh
nix eval .#hostMetadata --json
```

CI uses the same inventory for its build matrix.

## Using the modules

Under `inputs.euvlok`, import the default module for your platform:

| Platform   | System module           | Hjem integration      |
| ---------- | ----------------------- | --------------------- |
| NixOS      | `nixosModules.default`  | `nixosModules.hjem`   |
| nix-darwin | `darwinModules.default` | `darwinModules.hjem`  |

Import both modules for your platform, then configure the existing OS account.
The integration includes [Hjem Rum](https://snugnug.github.io/hjem-rum/), so
you can use its `rum.programs` options directly:

```nix
hjem.users.alice = {
  imports = [ inputs.euvlok.hjemModules.default ];
  rum.programs.fastfetch.enable = true;
};
```

For a standalone home, export a Hjem configuration instead:

```nix
hjemConfigurations.alice = inputs.euvlok.lib.hjemConfiguration {
  system = "x86_64-linux";
  user = "alice";
  directory = "/home/alice";
  modules = [ inputs.euvlok.hjemModules.default ];
};
```

Run `nix run .#hjemConfigurations.alice.activate` as Alice. This switches the
standalone Hjem generation, then runs the profile's post-link commands. Put
`$HOME/.local/state/hjem/standalone/current-profile/bin` on `PATH`.

**First switch from Home Manager:** keep the previous system generation for
rollback. Back up your home, including mutable settings. Inspect existing
managed links and move aside any conflicting paths before activation; Hjem
does not inherit Home Manager's file inventory. Do not enable global clobbering
to resolve conflicts. Remove obsolete links only after checking the new
profile. On rollback, restore any paths moved aside during the cutover.

---

<p align="center">
  <sub>
    Made for our machines. Shared under the
    <a href="LICENSE">MIT license</a>
  </sub>
</p>
