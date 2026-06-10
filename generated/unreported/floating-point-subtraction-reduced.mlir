// the code below calculates (1.0 + sitofp minInt), and (-1.0 - sitofp minInt)
// but (-1.0 - sitofp minInt) gives you something ~= maxInt, which gets converted into poison
// same poison happens when -1 gets replaced by a larger number, e.g. (-171.0 - sitofp minInt)
// because floating point subtraction at this point is no longer exact.

// replicate with:
// mlir-opt --arith-expand --test-lower-to-llvm <file>.mlir | mlir-cpu-runner -e main --shared-libs ~/lib/mlir_c_runner --entry-point-result void

"builtin.module"() ({
    ^bb0(): 
        "func.func"() ({
            ^bb0(): 
                %1 = arith.constant -9223372036854775808 : i64
                %2 = arith.sitofp %1 : i64 to f64 // -9.22337e+18 = sitofp -9223372036854775808
                %p1 = arith.constant 1.0e+17 : f64
                %n1 = arith.constant -1.0e+17 : f64
                %minFpAdd1 = arith.addf %p1, %2 : f64
                %minFpSub1 = arith.subf %n1, %2 : f64
                %minFpAdd1Int = arith.fptosi %minFpAdd1 : f64 to i64 
                %minFpSub1Int = arith.fptosi %minFpSub1 : f64 to i64 // should be same result as above, but is poison
                
                vector.print %minFpAdd1 : f64
                vector.print %minFpSub1 : f64
                vector.print %minFpAdd1Int : i64
                vector.print %minFpSub1Int : i64 // poison
                func.return
            }) {sym_name="main", function_type=() -> ()} : () -> ()
    }) : () -> ()