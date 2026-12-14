# ruby-debs — Building Old Rubies’ .deb Packages

all: build

build: clean
	docker build --output type=local,dest=. ./

clean:
	rm -f *.deb
