# Host tests for the Zen-C door core. Device build: see ../../../docs/BUILD.md
ZC ?= zc
B  := build
.PHONY: test clean
test:
	@mkdir -p $(B)
	$(ZC) transpile --freestanding core/door.zc -o $(B)/door_zc.c
	$(ZC) transpile tests/test_door.zc -o $(B)/test_door_zc.c
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -DZC_FUNC= -DZC_GLOBAL=static -c $(B)/door_zc.c -o $(B)/door.o
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -c $(B)/test_door_zc.c -o $(B)/test.o
	gcc -fsanitize=address,undefined $(B)/door.o $(B)/test.o -o $(B)/test_door
	./$(B)/test_door
clean:
	rm -rf $(B)
