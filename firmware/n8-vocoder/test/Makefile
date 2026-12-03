# Host build of the library and the round-trip test: make -C test && ./test/roundtrip in.raw out.raw
CXX ?= g++
CC ?= gcc
SRC := $(wildcard ../src/*.cc)
CXXFLAGS ?= -O2
FLAGS := -std=c++17 -fno-exceptions -fno-rtti -DN8_FIT_DECIMATE=16 -I../include -I../src

roundtrip: roundtrip.c $(SRC)
	$(CC) -O2 -I../include -c roundtrip.c -o roundtrip.o
	$(CXX) $(CXXFLAGS) $(FLAGS) roundtrip.o $(SRC) -o $@

clean:
	rm -f roundtrip roundtrip.o
.PHONY: clean
