{
  flake.modules.nixos.server = { lib, config, ... }: let
    inherit (lib) mkOption types;

    groups = lib.filter (g: g.enable) (lib.attrValues config.my.data_groups);

    data_group_type = types.submodule ({ name, ... }: {
      options = {
        enable = lib.mkEnableOption "the ${name} shared data group";

        path = mkOption {
          type = types.strMatching "/.*";
          description = "Absolute path of the directory that holds the shared data.";
        };

        group = mkOption {
          type = types.str;
          default = name;
          defaultText = lib.literalExpression "<name>";
          description = "Group that owns the data. Defaults to the attribute name.";
        };

        owner = mkOption {
          type = types.str;
          default = "root";
          description = "Owner of the data directory.";
        };

        dirMode = mkOption {
          type = types.str;
          default = "2770";
          description = "Mode of the data directory (setgid by default so new entries inherit the group).";
        };

        acl = mkOption {
          type = types.nullOr types.str;
          default = "rwx";
          description = "Group ACL granted on the directory and inherited as a default ACL. null disables ACLs.";
        };

        accessAcl = mkOption {
          type = types.bool;
          default = false;
          description = "Also apply the group ACL recursively to all existing entries (migration helper).";
        };

        recursive = mkOption {
          type = types.bool;
          default = false;
          description = "Recursively normalise ownership/mode of the existing tree on every activation.";
        };

        umask = mkOption {
          type = types.str;
          default = "0027";
          description = "UMask applied to every writer service.";
        };

        writers = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Systemd services that write into this directory. They get the group and UMask.";
        };

        members = mkOption {
          type = types.listOf types.str;
          default = [ ];
          description = "Extra users to add to the group.";
        };
      };
    });

    tmpfilesFor = g: let
      ids = { user = g.owner; inherit (g) group; };
      hasAcl = g.acl != null;
    in {
      ${g.path} =
        { d = ids // { mode = g.dirMode; }; }
        // lib.optionalAttrs hasAcl {
          "a+".argument = lib.concatStringsSep "," [
            "d:g::${g.acl}"
            "d:g:${g.group}:${g.acl}"
            "d:m::${g.acl}"
            "d:o::---"
          ];
        }
        // lib.optionalAttrs (hasAcl && g.accessAcl) {
          "A+".argument = "g:${g.group}:${g.acl}";
        }
        // lib.optionalAttrs g.recursive {
          # "~" masks the mode per entry: files without x bits stay
          # non-executable, and setgid is only kept on directories.
          Z = ids // { mode = "~${g.dirMode}"; };
        };
    };

    writersFor = g: lib.genAttrs g.writers (_: {
      serviceConfig = {
        UMask = lib.mkForce g.umask;
        SupplementaryGroups = [ g.group ];
      };
    });
  in {
    options.my.data_groups = mkOption {
      type = types.attrsOf data_group_type;
      default = { };
      description = "Shared data directories with an owning group, ACLs and writer services.";
    };

    config = {
      users.groups = lib.mkMerge (map (g: { ${g.group}.members = g.members; }) groups);
      systemd.tmpfiles.settings."10-data-groups" = lib.mkMerge (map tmpfilesFor groups);
      systemd.services = lib.mkMerge (map writersFor groups);
    };
  };
}
