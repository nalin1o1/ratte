module {
    func.func @main() {
        %3 = call @gt_i8_max() : () -> index
        %4 = arith.index_cast %3 : index to i8
        %5 = arith.index_cast %4 : i8 to index
        vector.print str "%3="
        vector.print %3 : index
        vector.print str "%4="
        vector.print %4 : i8
        vector.print str "%5="
        vector.print %5 : index
        return
    }
    func.func @gt_i8_max() -> index {
        %max = arith.constant 256 : index
        return %max : index
    }
}