# Host tests for the portable door core. Device build: see ../../../docs/BUILD.md
.PHONY: test clean
test:
	gcc -std=c11 -Wall -Wextra -Werror -fsanitize=address,undefined -o /tmp/test_door tests/test_door.c core/door.c && /tmp/test_door
clean:
	rm -f /tmp/test_door
