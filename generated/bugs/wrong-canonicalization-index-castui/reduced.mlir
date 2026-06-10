// canonicalization removes the cast %4. 
// this is incorrect here as the cast is necessary to keep the value within the range of i8
module {
    func.func @main() {
        %c = arith.constant 100 : i64
        %0 = call @c0() : () -> i64
        %1 = arith.muli %c, %0 : i64 // 100^2
        %2 = arith.index_castui %1 : i64 to index // 100^2 
        %3 = arith.index_castui %2 : index to i8 // should be within [-128, 128)
        %4 = arith.index_castui %3 : i8 to index // should be within [-128, 128)
        vector.print str "%c="
        vector.print %c : i64
        vector.print str "%0="
        vector.print %0 : i64
        vector.print str "%1="
        vector.print %1 : i64
        vector.print str "%2="
        vector.print %2 : index
        vector.print str "%3="
        vector.print %3 : i8
        vector.print str "%4="
        vector.print %4 : index
        return
    }
    func.func @c0() -> i64 {
        %cl = arith.constant 100 : i64
        return %cl : i64
    }
}