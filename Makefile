# ruby-debs — Building Old Rubies’ .deb Packages

all: build

build:
	docker build --output type=local,dest=. ./

clean:
	rm *.deb
