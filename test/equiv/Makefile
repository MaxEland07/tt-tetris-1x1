SRC = ../../src/hvsync_generator.v ../../src/tt_um_vga_example.v
SIM = obj_dir/sim

all: $(SIM)
	./$(SIM) 3600 1 0 2 1
	./$(SIM) 1500 2 35
	./$(SIM) 2400 3 100

$(SIM): top.sv reference_1x2.v sim.cpp $(SRC)
	verilator --cc --exe --build -O3 -CFLAGS -O2 -Wno-fatal -Wno-lint --x-initial 0 \
	  --top-module top top.sv reference_1x2.v $(SRC) sim.cpp -o sim

clean:
	rm -rf obj_dir

.PHONY: all clean
