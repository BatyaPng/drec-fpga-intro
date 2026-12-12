module sa_idle_we_fsm #(
    parameter SIZE = 4
) (
    input  logic clk,

    input  logic i_we,
    input  logic i_a_vld,

    output logic o_we [SIZE]
);

localparam CNT_WIDTH = SIZE > 1 ? $clog2(SIZE) : 1;

typedef enum logic {
    WRITE,
    EXEC
} state_t;

state_t state_ff = EXEC;
state_t state_next;

logic                 wr;
logic                 wr_last;
logic [CNT_WIDTH-1:0] wr_idx;
logic [CNT_WIDTH-1:0] cnt_ff;

logic                 col_we [SIZE][SIZE];

assign wr      = i_we & i_a_vld;
assign wr_idx  = state_ff == EXEC ? '0 : cnt_ff;
assign wr_last = wr_idx == CNT_WIDTH'(SIZE - 1);

always_comb begin
    state_next = state_ff;

    case (state_ff)
        WRITE: if (wr & wr_last)  state_next = EXEC;
        EXEC:  if (wr & ~wr_last) state_next = WRITE;
    endcase
end

always_ff @(posedge clk)
    state_ff <= state_next;

always_ff @(posedge clk)
    if (wr)
        cnt_ff <= wr_idx + 1;

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_col_we
        assign col_we[j][0] = wr & (wr_idx == CNT_WIDTH'(SIZE - 1 - j));

        for (genvar d = 0; d < j; d++) begin: gen_dly
            always_ff @(posedge clk)
                col_we[j][d+1] <= col_we[j][d];
        end

        assign o_we[j] = col_we[j][j];
    end
endgenerate

endmodule
