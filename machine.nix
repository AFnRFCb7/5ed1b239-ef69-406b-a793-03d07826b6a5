{
    inputs =
        {
            candidate.url = "path:./candidate" ;
            nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
        } ;
    outputs =
        { candidate , nixpkgs , self } :
            let
                system = "x86_64-linux" ;
                pkgs = import nixpkgs { inherit system; } ;
                in
                {
                    checks.${ system } = ( candidate.lib { } ).checks system pkgs.testers.runNixOSTest ;
                } ;
}