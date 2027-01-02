# packages.yorbrowser.com

The Linux repositories of [Yor](https://github.com/yorbrowser/yor), for apt, dnf, zypper and pacman.

It is a relay: this holds only the signed lists, under 1 MB. Each package is asked here and comes from
[Yor's releases on GitHub](https://github.com/yorbrowser/yor/releases), and the package manager compares it with the signed list.

`scripts/publish-packages.sh <version>` in Yor's repository writes everything here. Nothing is edited by hand.

To run it: `docker build -t yor-packages . && docker run --rm -p 8080:80 yor-packages`
