# Default compiler
CC = gcc
# If CROSS_COMPILE is specified, prefix it to the compiler
ifdef CROSS_COMPILE
	CC = $(CROSS_COMPILE)gcc
endif

# Target executable name
TARGET = writer

# Source files
SRC = writer.c
# Object files (replaces .c with .o)
OBJ = $(SRC:.c=.o)

# Compiler flags
CFLAGS = -Wall -Werror

# Default target
all: $(TARGET)

# Link the object files to create the executable
$(TARGET): $(OBJ)
	$(CC) $(CFLAGS) -o $(TARGET) $(OBJ)

# Compile source files into object files
%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

# Clean target
clean:
	rm -f $(TARGET) *.o

.PHONY: all clean