`timescale 1ns / 1ps



module axi_slave (
    input  logic        ACLK,
    input  logic        ARESETn,
    // AW channel
    input  logic [31:0] AWADDR,
    input  logic        AWVALID,
    output logic        AWREADY,
    // W channel
    input  logic [31:0] WDATA,
    input  logic        WVALID,
    output logic        WREADY,
    // B channel
    output logic [ 1:0] BRESP,
    output logic        BVALID,
    input  logic        BREADY,
    // AR channel
    input  logic [31:0] ARADDR,
    input  logic        ARVALID,
    output logic        ARREADY,
    // R channel
    output logic [31:0] RDATA,
    output logic        RVALID,
    input  logic        RREADY,
    output logic [ 1:0] RRESP
);
    logic [31:0] slv_reg0, slv_reg1, slv_reg2, slv_reg3;

    logic [31:0] aw_addr, w_data, ar_addr;
    logic aw_done, w_done, ar_done;

    /***********************Write Transaction********************/
    // AW channel
    typedef enum logic {
        AW_IDLE,
        AW_READY
    } aw_state_e;

    aw_state_e aw_state, aw_state_next;

    always_ff @(posedge ACLK) begin
        if (!ARESETn) begin
            aw_state <= AW_IDLE;
        end else begin
            aw_state <= aw_state_next;
        end
    end

    always_comb begin
        aw_addr       = AWADDR;
        AWREADY       = 1'b0;
        aw_state_next = aw_state;
        case (aw_state)
            AW_IDLE: begin
                AWREADY = 1'b0;
                if (AWVALID) begin
                    aw_state_next = AW_READY;
                end
            end
            AW_READY: begin
                aw_addr = AWADDR;
                AWREADY = 1'b1;
                aw_state_next = AW_IDLE;

            end
            default: begin
                aw_addr       = AWADDR;
                AWREADY       = 1'b0;
                aw_state_next = AW_IDLE;
            end
        endcase
    end

    // W channel
    typedef enum logic {
        W_IDLE,
        W_READY
    } w_state_e;

    w_state_e w_state, w_state_next;

    always_ff @(posedge ACLK) begin
        if (!ARESETn) begin
            w_state <= W_IDLE;
        end else begin
            w_state <= w_state_next;
        end
    end

    always_comb begin
        WREADY       = 1'b0;
        w_state_next = w_state;
        case (w_state)
            W_IDLE: begin
                WREADY = 1'b0;
                if (WVALID & AWVALID & AWREADY) begin
                    w_state_next = W_READY;
                end
            end
            W_READY: begin
                WREADY = 1'b1;
                w_state_next = W_IDLE;
                case (aw_addr[3:2])
                    2'd0: slv_reg0 = WDATA;
                    2'd1: slv_reg1 = WDATA;
                    2'd2: slv_reg2 = WDATA;
                    2'd3: slv_reg3 = WDATA;
                endcase
            end
            default: begin
                WREADY       = 1'b0;
                w_state_next = W_IDLE;
            end
        endcase
    end


    // B channel
    typedef enum logic {
        B_IDLE,
        B_VALID
    } b_state_e;

    b_state_e b_state, b_state_next;

    always_ff @(posedge ACLK) begin
        if (!ARESETn) begin
            b_state <= B_IDLE;
        end else begin
            b_state <= b_state_next;
        end
    end

    always_comb begin
        BVALID       = 1'b0;
        BRESP        = 2'b00;
        b_state_next = b_state;
        case (b_state)
            B_IDLE: begin
                BVALID = 1'b0;
                if (WVALID & WREADY) begin
                    b_state_next = B_VALID;
                end
            end
            B_VALID: begin
                BRESP  = 2'b00;
                BVALID = 1'b1;
                if (BVALID & BREADY) begin
                    b_state_next = B_IDLE;
                end
            end
            default: begin
                BRESP = 2'b00;
                BVALID = 1'b0;
                b_state_next = B_IDLE;
            end
        endcase
    end


    /*******************READ Transaction******************/
    // AR channel
    typedef enum logic {
        AR_IDLE,
        AR_READY
    } ar_state_e;

    ar_state_e ar_state, ar_state_next;

    always_ff @(posedge ACLK) begin
        if (!ARESETn) begin
            ar_state <= AR_IDLE;
        end else begin
            ar_state <= ar_state_next;
        end
    end

    always_comb begin
        ar_addr       = ARADDR;

        ARREADY       = 1'b0;
        ar_state_next = ar_state;
        case (ar_state)
            AR_IDLE: begin
                ARREADY = 1'b0;
                if (ARVALID) begin
                    ar_state_next = AR_READY;
                end
            end
            AR_READY: begin
                ar_addr = ARADDR;
                ARREADY = 1'b1;
                ar_state_next = AR_IDLE;

            end
            default: begin
                ARREADY       = 1'b0;
                ar_addr       = ARADDR;
                ar_state_next = AR_IDLE;
            end
        endcase
    end


    // R channel
    typedef enum logic {
        R_IDLE,
        R_VALID
    } r_state_e;

    r_state_e r_state, r_state_next;

    always_ff @(posedge ACLK) begin
        if (!ARESETn) begin
            r_state <= R_IDLE;
        end else begin
            r_state <= r_state_next;
        end
    end

    always_comb begin
        RVALID       = 1'b0;
        RRESP        = 2'b00;
        r_state_next = r_state;
        case (r_state)
            R_IDLE: begin
                RVALID = 1'b0;
                if (ARVALID & ARREADY) begin
                    r_state_next = R_VALID;
                end
            end
            R_VALID: begin
                RVALID = 1'b1;
                RRESP  = 2'b00;
                case (ar_addr[3:2])
                    2'd0: RDATA = slv_reg0;
                    2'd1: RDATA = slv_reg1;
                    2'd2: RDATA = slv_reg2;
                    2'd3: RDATA = slv_reg3;
                endcase
                if (RVALID & RREADY) begin
                    r_state_next = R_IDLE;
                end
            end
            default: begin
                RVALID       = 1'b0;
                r_state_next = R_IDLE;
            end
        endcase
    end
endmodule
