{
    inputs =
        {
            module.url = "path:./module" ;
            nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
        } ;
    outputs =
        { module , nixpkgs } :
            let
                system = "x86_64-linux" ;
                pkgs = import nixpkgs { inherit system; } ;
                in
                {
                    checks.${ system } = ( module.lib { } ).checks system pkgs.testers.runNixOSTest ;
                } ;
}