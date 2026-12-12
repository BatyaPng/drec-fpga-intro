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

logic                 shift_wr_ff     [SIZE-1];
logic [CNT_WIDTH-1:0] shift_wr_idx_ff [SIZE-1];

assign wr      = i_we && i_a_vld;
assign wr_idx  = state_ff == EXEC ? '0 : cnt_ff;
assign wr_last = wr_idx == CNT_WIDTH'(SIZE - 1);

always_comb begin
    case (state_ff)
        WRITE: state_next = wr && wr_last  ? EXEC  : WRITE;
        EXEC:  state_next = wr && !wr_last ? WRITE : EXEC;
    endcase
end

always_ff @(posedge clk)
    state_ff <= state_next;

always_ff @(posedge clk)
    cnt_ff <= wr ? wr_idx + 1 : cnt_ff;

always_ff @(posedge clk)
    shift_wr_ff[0] <= wr;

always_ff @(posedge clk)
    shift_wr_idx_ff[0] <= wr_idx;

generate
    for (genvar i = 1; i < SIZE - 1; i++) begin: gen_shift
        always_ff @(posedge clk)
            shift_wr_ff[i] <= shift_wr_ff[i-1];

        always_ff @(posedge clk)
            shift_wr_idx_ff[i] <= shift_wr_idx_ff[i-1];
    end
endgenerate

assign o_we[0] = wr && wr_idx == CNT_WIDTH'(SIZE - 1);

generate
    for (genvar j = 1; j < SIZE; j++) begin: gen_col_we
        assign o_we[j] = shift_wr_ff[j-1] && shift_wr_idx_ff[j-1] == CNT_WIDTH'(SIZE - 1 - j);
    end
endgenerate

endmodule
