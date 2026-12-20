{ pkgs, mkEnv }:
let
  makeEnv =
    withExtras:
    mkEnv {
      inherit pkgs;
      modules = [
        {
          nixidy = {
            target = {
              repository = "https://example.org/test";
              branch = "main";
            };
            bootstrapManifest.enable = withExtras;
            extraFiles = pkgs.lib.optionalAttrs withExtras { "docs/README".text = "hello"; };
          };
          applications = {
            empty = { };
            sample = {
              output.path = "nested/sample";
              resources.configMaps = {
                "first.config".data.text = "first\n---\nlast\n";
                second.data.enable = "true";
              };
            };
          };
        }
      ];
    };
  env = makeEnv true;
  plain = makeEnv false;
in
pkgs.runCommand "check-rendered-manifests" { nativeBuildInputs = [ pkgs.yq-go ]; } ''
  cd ${plain.environmentPackage}
  test -L nested/sample
  test ! -e bootstrap.yaml
  test ! -e docs
  diff -r nested ${env.environmentPackage}/nested
  cd ${env.environmentPackage}
  test -L nested/sample
  test -d empty
  test -z "$(ls -A empty)"
  test "$(cat docs/README)" = hello
  cmp bootstrap.yaml ${env.bootstrapPackage}/Application-apps.yaml
  cd nested/sample
  test "$(find . -type f -o -type l | wc -l)" = 2
  ${pkgs.lib.concatMapStringsSep "\n" (obj: ''
    printf '%s\n' ${pkgs.lib.escapeShellArg (builtins.toJSON obj)} | yq -P | cmp - ConfigMap-${
      builtins.replaceStrings [ "." ] [ "-" ] obj.metadata.name
    }.yaml
  '') env.config.applications.sample.objects}
  touch "$out"
''
