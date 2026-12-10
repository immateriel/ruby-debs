## Build Ruby .deb pkgs with last supported Rubygems and Bundler

```sh
git clone git@github.com:immateriel/ruby-debs .
cd ruby-debs
make # takes about 5-10 minutes
ls -la
```

```console
.rw-r--r-- […] 15 MB […] ruby-2.4_2.4.10_amd64.deb
.rw-r--r-- […] 16 MB […] ruby-2.7_2.7.8_amd64.deb
```

## Also published as Github Release pkgs

To use in Dockerfile with

```docker
ADD --link --checksum=sha256:abc123 https://github.com/immateriel/ruby-debs/releases/download/[tag]/ruby-2.4_2.4.10_amd64.deb /dest/in/image
ADD --link --checksum=sha256:def456 https://github.com/immateriel/ruby-debs/releases/download/[tag]/ruby-2.7_2.7.8_amd64.deb /dest/in/image
```
Or with your config manager
