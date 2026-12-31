# Add hardware TPM support
{
  config,
  lib,
  ...
}: let
  patchPackages = [
    # I don't know how to ignore errors in
    # lib.filterAttrs (name: pkg: pkg.pname == "kanidm") pkgs
    # to build this automatically
    "kanidm_1_12"
  ];

  inherit (lib) genAttrs' nameValuePair replaceString;
  cfg = config.services.kanidm;
  hsm_type = cfg.unix.settings.hsm_type;
  hwtpmRequested = hsm_type == "tpm" || hsm_type == "tpm_if_possible";
in {
  # config validation
  options.services.kanidm.unix.settings = let
    inherit (lib) mkOption types;
  in {
    # validate hsm_type to prevent weird errors when hsm_type=gibberish
    hsm_type = mkOption {
      default = "tpm_if_possible";
      description = ''
        Kanidm unix will bind all cached credentials and internal private keys
        to a local Hardware Security Module (HSM) to prevent exfiltration and
        attacks against these.

        * soft: A software hsm that encrypts all local key material
        * tpm: Use a tpm for all key storage and binding
        * tpm_if_possible: If a hardware tpm exists it is used, otherwise fall
          back to the software tpm. If the hardware tpm has previously been
          used, software tpm will not be used.
      '';
      type = types.enum ["soft" "tpm" "tpm_if_possible"];
    };
    # we the tcti device path to allow access by the service
    tpm_tcti_name = mkOption {
      default = "device:/dev/tpmrm0";
      description = ''
        If using `hsm_type = "tpm"`, this allows configuration of the
        [TCTI name](https://tpm2-tools.readthedocs.io/en/latest/man/common/tcti/)
        of the tpm to use.

        You should leave this value as the default kernel resource manager.
      '';
      type = types.strMatching "(device:/dev/|mssim:|tabrmd:).*";
    };
  };

  config = {
    # ensure package has the tpm feature if using "tpm_if_possible" or "tpm"
    assertions = [
      {
        assertion = hwtpmRequested || (builtins.elem "tpm" cfg.package.cargoBuildFeatures);
        message = ''
          Kanidm must be built with the "tpm" feature to use a hardware TPM.
          Set `kanidm.package = pkgs.kanidmTPM_...` or `kanidm.unix.settings.hsm_type = "soft"`
        '';
      }
    ];

    # kanidm-unixd needs tpm access if configured
    systemd.services.kanidm-unixd.serviceConfig = let
      tctiName = builtins.head (lib.splitString ":" cfg.unix.settings.tpm_tcti_name);
      tctiConfig = lib.removePrefix (tctiName + ":") cfg.unix.settings.tpm_tcti_name;
    in
      lib.mkIf (hwtpmRequested && tctiName == "device") {
        BindPaths = [tctiConfig];
        SupplementaryGroups = ["tss"];
        PrivateUsers = lib.mkForce false;
      };
    users.users.kanidm-unixd = (lib.mkIf config.services.kanidm.unix.enable) {extraGroups = ["tss"];};

    # packages
    nixpkgs.overlays = [
      (final: prev:
        genAttrs' patchPackages (
          origPkgName:
            nameValuePair
            (replaceString "kanidm" "kanidmTPM" origPkgName)
            (prev.${origPkgName}.overrideAttrs (_: prevAttrs: {
              cargoBuildFeatures = (prevAttrs.cargoBuildFeatures or []) ++ ["tpm"];
              buildInputs = (prevAttrs.buildInputs or []) ++ [final.tpm2-tss];
              nativeBuildInputs = (prevAttrs.nativeBuildInputs or []) ++ [final.rustPlatform.bindgenHook];
              meta =
                prevAttrs.meta
                // {
                  description = prevAttrs.meta.description + ", with hardware TPM support";
                };
            }))
        ))
    ];
  };
}
