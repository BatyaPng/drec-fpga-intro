module we_fsm #(
    parameter SIZE = 4
) (
    input  logic clk,
    input  logic rst_n,

    // write enable and valid of row 0 (row 0 has no skew)
    input  logic i_we,
    input  logic i_a_vld,

    // write enable per column
    output logic o_we [SIZE]
);

localparam CNT_WIDTH = SIZE > 1 ? $clog2(SIZE) : 1;

// WRITE: b is being loaded, EXEC: b is loaded
typedef enum logic {
    WRITE,
    EXEC
} state_t;

state_t state_ff;
state_t state_next;

logic                 wr;
logic                 cnt_last;
logic [CNT_WIDTH-1:0] cnt_ff;

assign wr       = i_we & i_a_vld;
assign cnt_last = cnt_ff == CNT_WIDTH'(SIZE - 1);

always_comb begin
    state_next = state_ff;

    case (state_ff)
        WRITE: if (wr & cnt_last)  state_next = EXEC;
        EXEC:  if (wr & ~cnt_last) state_next = WRITE;
    endcase
end

always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        state_ff <= WRITE;
    else
        state_ff <= state_next;
end

// write counter: n-th write goes to column SIZE-1-n
always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n)
        cnt_ff <= '0;
    else if (wr & cnt_last)
        cnt_ff <= '0;
    else if (wr)
        cnt_ff <= cnt_ff + 1;
end

// column we, delayed by column index to meet its b
generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_col_we
        logic col_we [j+1];

        assign col_we[0] = wr & (cnt_ff == CNT_WIDTH'(SIZE - 1 - j));

        for (genvar d = 0; d < j; d++) begin: gen_dly
            always_ff @(posedge clk or negedge rst_n) begin
                if (~rst_n)
                    col_we[d+1] <= 1'b0;
                else
                    col_we[d+1] <= col_we[d];
            end
        end

        assign o_we[j] = col_we[j];
    end
endgenerate

endmodule
