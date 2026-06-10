"builtin.module"() ({
    ^bb0(): 
        "func.func"() ({
            ^bb0(): 
                %0 = "arith.constant"() {value=22 : i64} : () -> (i64)
                %1 = "arith.constant"() {value=22 : i64} : () -> (i64)
                %2 = "arith.constant"() {value=-0.6666666666666666 : f64} : () -> (f64)
                %3 = "arith.constant"() {value=1.3333333333333333 : f64} : () -> (f64)
                %4 = "arith.maxui"(%0, %1) : (i64, i64) -> (i64)
                %5, %6 = "arith.addui_extended"(%1, %0) : (i64, i64) -> (i64, i1)
                %7 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %8 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %9 = "arith.minui"(%4, %8) : (i64, i64) -> (i64)
                %10 = "arith.maxui"(%9, %7) : (i64, i64) -> (i64)
                %11 = "arith.shrui"(%0, %10) : (i64, i64) -> (i64)
                %12 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %13 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %14 = "arith.minui"(%0, %13) : (i64, i64) -> (i64)
                %15 = "arith.maxui"(%14, %12) : (i64, i64) -> (i64)
                %16 = "arith.shrsi"(%11, %15) : (i64, i64) -> (i64)
                %17 = "arith.addf"(%3, %2) : (f64, f64) -> (f64)
                %18, %19 = "arith.mulsi_extended"(%11, %9) : (i64, i64) -> (i64, i64)
                %20 = "arith.andi"(%0, %12) : (i64, i64) -> (i64)
                %21 = "arith.muli"(%18, %19) : (i64, i64) -> (i64)
                %22 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %23 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %24 = "arith.cmpi"(%6, %22) {predicate=0 : i64} : (i1, i1) -> (i1)
                %25 = "scf.if"(%24) ({
                    ^bb0(): 
                        %26 = "arith.divui"(%6, %23) : (i1, i1) -> (i1)
                        "scf.yield"(%26) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %27 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %28 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %29 = "arith.cmpi"(%6, %27) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %30 = "arith.cmpi"(%6, %28) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %31 = "arith.andi"(%29, %30) : (i1, i1) -> (i1)
                        %32 = "arith.divui"(%6, %6) : (i1, i1) -> (i1)
                        "scf.yield"(%32) : (i1) -> ()
                    }) : (i1) -> (i1)
                %33 = "arith.muli"(%18, %7) : (i64, i64) -> (i64)
                %34, %35 = "arith.mului_extended"(%20, %11) : (i64, i64) -> (i64, i64)
                %36 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %37 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %38 = "arith.cmpi"(%7, %36) {predicate=0 : i64} : (i64, i64) -> (i1)
                %39 = "scf.if"(%38) ({
                    ^bb0(): 
                        %40 = "arith.remui"(%4, %37) : (i64, i64) -> (i64)
                        "scf.yield"(%40) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %41 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %42 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %43 = "arith.cmpi"(%7, %41) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %44 = "arith.cmpi"(%4, %42) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %45 = "arith.andi"(%43, %44) : (i1, i1) -> (i1)
                        %46 = "arith.remui"(%4, %7) : (i64, i64) -> (i64)
                        "scf.yield"(%46) : (i64) -> ()
                    }) : (i1) -> (i64)
                %47 = "arith.minui"(%8, %5) : (i64, i64) -> (i64)
                %48 = "arith.mulf"(%3, %3) : (f64, f64) -> (f64)
                %49 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %50 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %51 = "arith.minui"(%14, %50) : (i64, i64) -> (i64)
                %52 = "arith.maxui"(%51, %49) : (i64, i64) -> (i64)
                %53 = "arith.shrsi"(%8, %52) : (i64, i64) -> (i64)
                %54 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %55 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %56 = "arith.minui"(%36, %55) : (i64, i64) -> (i64)
                %57 = "arith.maxui"(%56, %54) : (i64, i64) -> (i64)
                %58 = "arith.shli"(%21, %57) : (i64, i64) -> (i64)
                %59 = "arith.andi"(%13, %58) : (i64, i64) -> (i64)
                %60 = "arith.andi"(%22, %38) : (i1, i1) -> (i1)
                %61 = "arith.addi"(%13, %58) : (i64, i64) -> (i64)
                %62 = "arith.xori"(%47, %13) : (i64, i64) -> (i64)
                %63 = "arith.minsi"(%47, %8) : (i64, i64) -> (i64)
                %64 = "arith.xori"(%56, %58) : (i64, i64) -> (i64)
                %65 = "arith.xori"(%53, %47) : (i64, i64) -> (i64)
                %66 = "arith.subi"(%1, %35) : (i64, i64) -> (i64)
                %67 = "arith.ori"(%33, %61) : (i64, i64) -> (i64)
                %68 = "arith.subf"(%2, %48) : (f64, f64) -> (f64)
                %69 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %70 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %71 = "arith.minui"(%38, %70) : (i1, i1) -> (i1)
                %72 = "arith.maxui"(%71, %69) : (i1, i1) -> (i1)
                %73 = "arith.shrsi"(%23, %72) : (i1, i1) -> (i1)
                %74 = "arith.subf"(%68, %17) : (f64, f64) -> (f64)
                %75 = "arith.constant"() {value=-18.0 : f64} : () -> (f64)
                %1735 = "arith.constant"() {value=-17 : i64} : () -> (i64)
                %1736 = "arith.constant"() {value=-2 : i64} : () -> (i64)
                %1737 = "arith.constant"() {value=0.3231959418050556 : f64} : () -> (f64)
                %1738 = "arith.constant"() {value=24.06896551724138 : f64} : () -> (f64)
                %1739 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1740 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1741 = "arith.minui"(%1736, %1740) : (i64, i64) -> (i64)
                %1742 = "arith.maxui"(%1741, %1739) : (i64, i64) -> (i64)
                %1743 = "arith.shrsi"(%1735, %1742) : (i64, i64) -> (i64)
                %1744 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1745 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1746 = "arith.cmpi"(%1741, %1744) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1747 = "scf.if"(%1746) ({
                    ^bb0(): 
                        %1748 = "arith.remui"(%1741, %1745) : (i64, i64) -> (i64)
                        "scf.yield"(%1748) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1749 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1750 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1751 = "arith.cmpi"(%1741, %1749) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1752 = "arith.cmpi"(%1741, %1750) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1753 = "arith.andi"(%1751, %1752) : (i1, i1) -> (i1)
                        %1754 = "arith.remui"(%1741, %1741) : (i64, i64) -> (i64)
                        "scf.yield"(%1754) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1755 = "arith.addi"(%1740, %1735) : (i64, i64) -> (i64)
                %1756, %1757 = "arith.addui_extended"(%1739, %1740) : (i64, i64) -> (i64, i1)
                %1758 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1759 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1760 = "arith.minui"(%1743, %1759) : (i64, i64) -> (i64)
                %1761 = "arith.maxui"(%1760, %1758) : (i64, i64) -> (i64)
                %1762 = "arith.shrsi"(%1742, %1761) : (i64, i64) -> (i64)
                %1763 = "arith.minui"(%1735, %1762) : (i64, i64) -> (i64)
                %1764 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1765 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1766 = "arith.minui"(%1745, %1765) : (i64, i64) -> (i64)
                %1767 = "arith.maxui"(%1766, %1764) : (i64, i64) -> (i64)
                %1768 = "arith.shrui"(%1744, %1767) : (i64, i64) -> (i64)
                %1769 = "arith.subf"(%1737, %1737) : (f64, f64) -> (f64)
                %1770, %1771 = "arith.mului_extended"(%1744, %1768) : (i64, i64) -> (i64, i64)
                %1772 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1773 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1774 = "arith.cmpi"(%1764, %1772) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1775 = "scf.if"(%1774) ({
                    ^bb0(): 
                        %1776 = "arith.remsi"(%1744, %1773) : (i64, i64) -> (i64)
                        "scf.yield"(%1776) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1777 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1778 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1779 = "arith.cmpi"(%1764, %1777) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1780 = "arith.cmpi"(%1744, %1778) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1781 = "arith.andi"(%1779, %1780) : (i1, i1) -> (i1)
                        %1782 = "scf.if"(%1781) ({
                            ^bb0(): 
                                %1783 = "arith.remsi"(%1744, %1773) : (i64, i64) -> (i64)
                                "scf.yield"(%1783) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1784 = "arith.remsi"(%1744, %1764) : (i64, i64) -> (i64)
                                "scf.yield"(%1784) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1782) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1785 = "arith.addf"(%1737, %1769) : (f64, f64) -> (f64)
                %1786, %1787 = "arith.addui_extended"(%1736, %1773) : (i64, i64) -> (i64, i1)
                %1788 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1789 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1790 = "arith.cmpi"(%1747, %1788) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1791 = "scf.if"(%1790) ({
                    ^bb0(): 
                        %1792 = "arith.floordivsi"(%1742, %1789) : (i64, i64) -> (i64)
                        "scf.yield"(%1792) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1793 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1794 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1795 = "arith.cmpi"(%1747, %1793) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1796 = "arith.cmpi"(%1742, %1794) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1797 = "arith.andi"(%1795, %1796) : (i1, i1) -> (i1)
                        %1798 = "scf.if"(%1797) ({
                            ^bb0(): 
                                %1799 = "arith.floordivsi"(%1742, %1789) : (i64, i64) -> (i64)
                                "scf.yield"(%1799) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1800 = "arith.floordivsi"(%1742, %1747) : (i64, i64) -> (i64)
                                "scf.yield"(%1800) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1798) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1801 = "arith.muli"(%1758, %1775) : (i64, i64) -> (i64)
                %1802 = "arith.maxui"(%1741, %1740) : (i64, i64) -> (i64)
                %1803 = "arith.constant"() {value=-3 : i64} : () -> (i64)
                %1804 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1805 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1806 = "arith.cmpi"(%1790, %1804) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1807 = "scf.if"(%1806) ({
                    ^bb0(): 
                        %1808 = "arith.remui"(%1757, %1805) : (i1, i1) -> (i1)
                        "scf.yield"(%1808) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1809 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1810 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1811 = "arith.cmpi"(%1790, %1809) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1812 = "arith.cmpi"(%1757, %1810) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1813 = "arith.andi"(%1811, %1812) : (i1, i1) -> (i1)
                        %1814 = "arith.remui"(%1757, %1790) : (i1, i1) -> (i1)
                        "scf.yield"(%1814) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1815 = "arith.andi"(%1756, %1802) : (i64, i64) -> (i64)
                %1816, %1817 = "arith.mului_extended"(%1763, %1761) : (i64, i64) -> (i64, i64)
                %1818 = "arith.ori"(%1806, %1757) : (i1, i1) -> (i1)
                %1819 = "arith.minsi"(%1789, %1816) : (i64, i64) -> (i64)
                %1820 = "arith.addf"(%1737, %1737) : (f64, f64) -> (f64)
                %1821 = "arith.maxui"(%1766, %1775) : (i64, i64) -> (i64)
                %1822 = "arith.ori"(%1819, %1744) : (i64, i64) -> (i64)
                %1823 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1824 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1825 = "arith.cmpi"(%1789, %1823) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1826 = "scf.if"(%1825) ({
                    ^bb0(): 
                        %1827 = "arith.remui"(%1758, %1824) : (i64, i64) -> (i64)
                        "scf.yield"(%1827) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1828 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1829 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1830 = "arith.cmpi"(%1789, %1828) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1831 = "arith.cmpi"(%1758, %1829) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1832 = "arith.andi"(%1830, %1831) : (i1, i1) -> (i1)
                        %1833 = "arith.remui"(%1758, %1789) : (i64, i64) -> (i64)
                        "scf.yield"(%1833) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1834 = "arith.mulf"(%1785, %1737) : (f64, f64) -> (f64)
                %1835 = "arith.subi"(%1787, %1825) : (i1, i1) -> (i1)
                %1836 = "arith.addf"(%1834, %1769) : (f64, f64) -> (f64)
                %1837 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1838 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1839 = "arith.minui"(%1817, %1838) : (i64, i64) -> (i64)
                %1840 = "arith.maxui"(%1839, %1837) : (i64, i64) -> (i64)
                %1841 = "arith.shli"(%1826, %1840) : (i64, i64) -> (i64)
                %1842, %1843 = "arith.addui_extended"(%1770, %1758) : (i64, i64) -> (i64, i1)
                %1844 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1845 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1846 = "arith.cmpi"(%1756, %1844) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1847 = "scf.if"(%1846) ({
                    ^bb0(): 
                        %1848 = "arith.floordivsi"(%1824, %1845) : (i64, i64) -> (i64)
                        "scf.yield"(%1848) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1849 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1850 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1851 = "arith.cmpi"(%1756, %1849) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1852 = "arith.cmpi"(%1824, %1850) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1853 = "arith.andi"(%1851, %1852) : (i1, i1) -> (i1)
                        %1854 = "scf.if"(%1853) ({
                            ^bb0(): 
                                %1855 = "arith.floordivsi"(%1824, %1845) : (i64, i64) -> (i64)
                                "scf.yield"(%1855) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1856 = "arith.floordivsi"(%1824, %1756) : (i64, i64) -> (i64)
                                "scf.yield"(%1856) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1854) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1857 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1858 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1859 = "arith.cmpi"(%1805, %1857) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1860 = "scf.if"(%1859) ({
                    ^bb0(): 
                        %1861 = "arith.remsi"(%1805, %1858) : (i1, i1) -> (i1)
                        "scf.yield"(%1861) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1862 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1863 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1864 = "arith.cmpi"(%1805, %1862) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1865 = "arith.cmpi"(%1805, %1863) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1866 = "arith.andi"(%1864, %1865) : (i1, i1) -> (i1)
                        %1867 = "scf.if"(%1866) ({
                            ^bb0(): 
                                %1868 = "arith.remsi"(%1805, %1858) : (i1, i1) -> (i1)
                                "scf.yield"(%1868) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1869 = "arith.remsi"(%1805, %1805) : (i1, i1) -> (i1)
                                "scf.yield"(%1869) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1867) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1870 = "arith.subf"(%1769, %1769) : (f64, f64) -> (f64)
                %1871 = "arith.addi"(%1857, %1774) : (i1, i1) -> (i1)
                %1872 = "arith.addi"(%1791, %1763) : (i64, i64) -> (i64)
                %1873 = "arith.subf"(%1820, %1738) : (f64, f64) -> (f64)
                %1874 = "arith.andi"(%1759, %1765) : (i64, i64) -> (i64)
                %1875 = "arith.addi"(%1815, %1742) : (i64, i64) -> (i64)
                %1876 = "arith.muli"(%1764, %1756) : (i64, i64) -> (i64)
                %1877 = "arith.maxsi"(%1756, %1736) : (i64, i64) -> (i64)
                %1878 = "arith.ori"(%1801, %1758) : (i64, i64) -> (i64)
                %1879 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1880 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1881 = "arith.cmpi"(%1746, %1879) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1882 = "scf.if"(%1881) ({
                    ^bb0(): 
                        %1883 = "arith.ceildivsi"(%1805, %1880) : (i1, i1) -> (i1)
                        "scf.yield"(%1883) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1884 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1885 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1886 = "arith.cmpi"(%1746, %1884) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1887 = "arith.cmpi"(%1805, %1885) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1888 = "arith.andi"(%1886, %1887) : (i1, i1) -> (i1)
                        %1889 = "scf.if"(%1888) ({
                            ^bb0(): 
                                %1890 = "arith.ceildivsi"(%1805, %1880) : (i1, i1) -> (i1)
                                "scf.yield"(%1890) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1891 = "arith.ceildivsi"(%1805, %1746) : (i1, i1) -> (i1)
                                "scf.yield"(%1891) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1889) : (i1) -> ()
                    }) : (i1) -> (i1)
                %sep = arith.constant -1337 : i64
                vector.print %sep : i64
                vector.print %1771 : i64
                vector.print %1882 : i1
                vector.print %1767 : i64
                %1892 = "func.call"(%1771, %1882, %1767) {callee=@func0} : (i64, i1, i64) -> (i64)
                "func.return"() : () -> ()
            }) {sym_name="main", function_type=() -> ()} : () -> ()
        "func.func"() ({
            ^bb0(%76 : i64, %77 : i1, %78 : i64): 
                %79 = "arith.constant"() {value=-12 : i64} : () -> (i64)
                %80 = "arith.constant"() {value=19 : i64} : () -> (i64)
                %81 = "arith.constant"() {value=-11.0 : f64} : () -> (f64)
                %82 = "arith.constant"() {value=26.0 : f64} : () -> (f64)
                %83 = "arith.andi"(%77, %77) : (i1, i1) -> (i1)
                %84 = "arith.constant"() {value=-4 : i64} : () -> (i64)
                %85, %86 = "func.call"(%78) {callee=@func1} : (i64) -> (i64, i64)
                %87 = "arith.ori"(%84, %86) : (i64, i64) -> (i64)
                %88 = "arith.negf"(%81) : (f64) -> (f64)
                %89 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %90 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %91 = "arith.cmpi"(%87, %89) {predicate=0 : i64} : (i64, i64) -> (i1)
                %sep = arith.constant 100006969 : i64
                vector.print %sep : i64
                vector.print %91 : i1
                vector.print %85 : i64
                vector.print %87 : i64
                %a93 = "arith.divsi"(%85, %87) : (i64, i64) -> (i64)
                // issue: floordivsi x / -1 still will give ub if x = min value + 1 

                vector.print %a93 : i64
                %6969 = arith.constant 6969 : i64
                %1337 = arith.constant 1337 : i64
                %92 = "scf.if"(%91) ({
                    ^bb0(): 
                        %93 = "arith.floordivsi"(%85, %90) : (i64, i64) -> (i64)
                        "scf.yield"(%93) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %94 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %95 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %96 = "arith.cmpi"(%87, %94) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %97 = "arith.cmpi"(%85, %95) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %98 = "arith.andi"(%96, %97) : (i1, i1) -> (i1)
                        %99 = "scf.if"(%98) ({
                            ^bb0(): 
                                vector.print %6969 : i64
                                %100 = "arith.floordivsi"(%85, %90) : (i64, i64) -> (i64)
                                "scf.yield"(%100) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                vector.print %1337 : i64 // went down this branch. indicating:
                                // divisor /= min num, or dividend /= -1, and that dividend /= 0
                                %101 = "arith.floordivsi"(%85, %87) : (i64, i64) -> (i64)
                                "scf.yield"(%101) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%99) : (i64) -> ()
                    }) : (i1) -> (i64)
                    vector.print %92 : i64 // CAUSES CRASH
                "func.return"(%76) : (i64) -> ()
            }) {sym_name="func0", function_type=(i64, i1, i64) -> (i64)} : () -> ()
        "func.func"() ({
            ^bb0(%1240 : i64): 
                %1241 = "arith.constant"() {value=-26 : i64} : () -> (i64)
                %1242 = "arith.constant"() {value=19 : i64} : () -> (i64)
                %1243 = "arith.constant"() {value=-3.0 : f64} : () -> (f64)
                %1244 = "arith.constant"() {value=-15.227272727272727 : f64} : () -> (f64)
                %1245 = "arith.ori"(%1241, %1242) : (i64, i64) -> (i64)
                %1246 = "arith.subf"(%1244, %1244) : (f64, f64) -> (f64)
                "arith.constant"() {value=0 : i64} : () -> (i64)
                %1247 = "arith.negf"(%1246) : (f64) -> (f64)
                %1248 = "arith.constant"() {value=-4 : i64} : () -> (i64)
                %1249 = "arith.negf"(%1243) : (f64) -> (f64)
                %1250 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1251 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1252 = "arith.minui"(%1248, %1251) : (i64, i64) -> (i64)
                %1253 = "arith.maxui"(%1252, %1250) : (i64, i64) -> (i64)
                %1254 = "arith.shli"(%1245, %1253) : (i64, i64) -> (i64)
                %1255 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1256 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1257 = "arith.minui"(%1248, %1256) : (i64, i64) -> (i64)
                %1258 = "arith.maxui"(%1257, %1255) : (i64, i64) -> (i64)
                %1259 = "arith.shli"(%1254, %1258) : (i64, i64) -> (i64)
                %1260 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1261 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1262 = "arith.cmpi"(%1242, %1260) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1263 = "scf.if"(%1262) ({
                    ^bb0(): 
                        %1264 = "arith.ceildivui"(%1255, %1261) : (i64, i64) -> (i64)
                        "scf.yield"(%1264) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1265 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1266 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1267 = "arith.cmpi"(%1242, %1265) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1268 = "arith.cmpi"(%1255, %1266) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1269 = "arith.andi"(%1267, %1268) : (i1, i1) -> (i1)
                        %1270 = "arith.ceildivui"(%1255, %1242) : (i64, i64) -> (i64)
                        "scf.yield"(%1270) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1271 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1272 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1273 = "arith.cmpi"(%1256, %1271) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1274 = "scf.if"(%1273) ({
                    ^bb0(): 
                        %1275 = "arith.floordivsi"(%1248, %1272) : (i64, i64) -> (i64)
                        "scf.yield"(%1275) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1276 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1277 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1278 = "arith.cmpi"(%1256, %1276) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1279 = "arith.cmpi"(%1248, %1277) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1280 = "arith.andi"(%1278, %1279) : (i1, i1) -> (i1)
                        %1281 = "scf.if"(%1280) ({
                            ^bb0(): 
                                %1282 = "arith.floordivsi"(%1248, %1272) : (i64, i64) -> (i64)
                                "scf.yield"(%1282) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1283 = "arith.floordivsi"(%1248, %1256) : (i64, i64) -> (i64)
                                "scf.yield"(%1283) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1281) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1284 = "arith.andi"(%1273, %1273) : (i1, i1) -> (i1)
                %1285 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1286 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1287 = "arith.cmpi"(%1241, %1285) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1288 = "scf.if"(%1287) ({
                    ^bb0(): 
                        %1289 = "arith.floordivsi"(%1274, %1286) : (i64, i64) -> (i64)
                        "scf.yield"(%1289) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1290 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1291 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1292 = "arith.cmpi"(%1241, %1290) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1293 = "arith.cmpi"(%1274, %1291) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1294 = "arith.andi"(%1292, %1293) : (i1, i1) -> (i1)
                        %1295 = "scf.if"(%1294) ({
                            ^bb0(): 
                                %1296 = "arith.floordivsi"(%1274, %1286) : (i64, i64) -> (i64)
                                "scf.yield"(%1296) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1297 = "arith.floordivsi"(%1274, %1241) : (i64, i64) -> (i64)
                                "scf.yield"(%1297) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1295) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1298 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1299 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1300 = "arith.cmpi"(%1284, %1298) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1301 = "scf.if"(%1300) ({
                    ^bb0(): 
                        %1302 = "arith.ceildivsi"(%1262, %1299) : (i1, i1) -> (i1)
                        "scf.yield"(%1302) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1303 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1304 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1305 = "arith.cmpi"(%1284, %1303) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1306 = "arith.cmpi"(%1262, %1304) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1307 = "arith.andi"(%1305, %1306) : (i1, i1) -> (i1)
                        %1308 = "scf.if"(%1307) ({
                            ^bb0(): 
                                %1309 = "arith.ceildivsi"(%1262, %1299) : (i1, i1) -> (i1)
                                "scf.yield"(%1309) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1310 = "arith.ceildivsi"(%1262, %1284) : (i1, i1) -> (i1)
                                "scf.yield"(%1310) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1308) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1311 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1312 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1313 = "arith.cmpi"(%1300, %1311) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1314 = "scf.if"(%1313) ({
                    ^bb0(): 
                        %1315 = "arith.ceildivui"(%1262, %1312) : (i1, i1) -> (i1)
                        "scf.yield"(%1315) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1316 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1317 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1318 = "arith.cmpi"(%1300, %1316) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1319 = "arith.cmpi"(%1262, %1317) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1320 = "arith.andi"(%1318, %1319) : (i1, i1) -> (i1)
                        %1321 = "arith.ceildivui"(%1262, %1300) : (i1, i1) -> (i1)
                        "scf.yield"(%1321) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1322, %1323 = "arith.mului_extended"(%1314, %1273) : (i1, i1) -> (i1, i1)
                %1324 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1325 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1326 = "arith.cmpi"(%1261, %1324) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1327 = "scf.if"(%1326) ({
                    ^bb0(): 
                        %1328 = "arith.floordivsi"(%1253, %1325) : (i64, i64) -> (i64)
                        "scf.yield"(%1328) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1329 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1330 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1331 = "arith.cmpi"(%1261, %1329) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1332 = "arith.cmpi"(%1253, %1330) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1333 = "arith.andi"(%1331, %1332) : (i1, i1) -> (i1)
                        %1334 = "scf.if"(%1333) ({
                            ^bb0(): 
                                %1335 = "arith.floordivsi"(%1253, %1325) : (i64, i64) -> (i64)
                                "scf.yield"(%1335) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1336 = "arith.floordivsi"(%1253, %1261) : (i64, i64) -> (i64)
                                "scf.yield"(%1336) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1334) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1337 = "arith.andi"(%1286, %1274) : (i64, i64) -> (i64)
                %1338, %1339 = "arith.addui_extended"(%1272, %1285) : (i64, i64) -> (i64, i1)
                %1340 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1341 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1342 = "arith.cmpi"(%1261, %1340) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1343 = "scf.if"(%1342) ({
                    ^bb0(): 
                        %1344 = "arith.divui"(%1286, %1341) : (i64, i64) -> (i64)
                        "scf.yield"(%1344) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1345 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1346 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1347 = "arith.cmpi"(%1261, %1345) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1348 = "arith.cmpi"(%1286, %1346) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1349 = "arith.andi"(%1347, %1348) : (i1, i1) -> (i1)
                        %1350 = "arith.divui"(%1286, %1261) : (i64, i64) -> (i64)
                        "scf.yield"(%1350) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1351 = "arith.minsi"(%1242, %1254) : (i64, i64) -> (i64)
                %1352 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1353 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1354 = "arith.cmpi"(%1271, %1352) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1355 = "scf.if"(%1354) ({
                    ^bb0(): 
                        %1356 = "arith.divui"(%1260, %1353) : (i64, i64) -> (i64)
                        "scf.yield"(%1356) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1357 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1358 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1359 = "arith.cmpi"(%1271, %1357) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1360 = "arith.cmpi"(%1260, %1358) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1361 = "arith.andi"(%1359, %1360) : (i1, i1) -> (i1)
                        %1362 = "arith.divui"(%1260, %1271) : (i64, i64) -> (i64)
                        "scf.yield"(%1362) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1363 = "arith.negf"(%1244) : (f64) -> (f64)
                %1364 = "arith.addi"(%1322, %1339) : (i1, i1) -> (i1)
                %1365 = "arith.subf"(%1244, %1249) : (f64, f64) -> (f64)
                %1366 = "arith.xori"(%1260, %1257) : (i64, i64) -> (i64)
                %1367 = "arith.ori"(%1351, %1240) : (i64, i64) -> (i64)
                %1368 = "arith.mulf"(%1243, %1363) : (f64, f64) -> (f64)
                %1369 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1370 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1371 = "arith.cmpi"(%1340, %1369) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1372 = "scf.if"(%1371) ({
                    ^bb0(): 
                        %1373 = "arith.remsi"(%1272, %1370) : (i64, i64) -> (i64)
                        "scf.yield"(%1373) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1374 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1375 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1376 = "arith.cmpi"(%1340, %1374) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1377 = "arith.cmpi"(%1272, %1375) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1378 = "arith.andi"(%1376, %1377) : (i1, i1) -> (i1)
                        %1379 = "scf.if"(%1378) ({
                            ^bb0(): 
                                %1380 = "arith.remsi"(%1272, %1370) : (i64, i64) -> (i64)
                                "scf.yield"(%1380) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1381 = "arith.remsi"(%1272, %1340) : (i64, i64) -> (i64)
                                "scf.yield"(%1381) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1379) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1382 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1383 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1384 = "arith.cmpi"(%1311, %1382) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1385 = "scf.if"(%1384) ({
                    ^bb0(): 
                        %1386 = "arith.remsi"(%1311, %1383) : (i1, i1) -> (i1)
                        "scf.yield"(%1386) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1387 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1388 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1389 = "arith.cmpi"(%1311, %1387) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1390 = "arith.cmpi"(%1311, %1388) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1391 = "arith.andi"(%1389, %1390) : (i1, i1) -> (i1)
                        %1392 = "scf.if"(%1391) ({
                            ^bb0(): 
                                %1393 = "arith.remsi"(%1311, %1383) : (i1, i1) -> (i1)
                                "scf.yield"(%1393) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1394 = "arith.remsi"(%1311, %1311) : (i1, i1) -> (i1)
                                "scf.yield"(%1394) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1392) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1395 = "arith.ori"(%1254, %1285) : (i64, i64) -> (i64)
                %1396 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1397 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1398 = "arith.minui"(%1255, %1397) : (i64, i64) -> (i64)
                %1399 = "arith.maxui"(%1398, %1396) : (i64, i64) -> (i64)
                %1400 = "arith.shrsi"(%1241, %1399) : (i64, i64) -> (i64)
                %1401 = "arith.negf"(%1246) : (f64) -> (f64)
                %1402 = "arith.addi"(%1327, %1261) : (i64, i64) -> (i64)
                %1403 = "arith.mulf"(%1249, %1249) : (f64, f64) -> (f64)
                %1404 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1405 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1406 = "arith.minui"(%1284, %1405) : (i1, i1) -> (i1)
                %1407 = "arith.maxui"(%1406, %1404) : (i1, i1) -> (i1)
                %1408 = "arith.shrsi"(%1364, %1407) : (i1, i1) -> (i1)
                %1409 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1410 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1411 = "arith.cmpi"(%1242, %1409) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1412 = "scf.if"(%1411) ({
                    ^bb0(): 
                        %1413 = "arith.divui"(%1271, %1410) : (i64, i64) -> (i64)
                        "scf.yield"(%1413) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1414 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1415 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1416 = "arith.cmpi"(%1242, %1414) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1417 = "arith.cmpi"(%1271, %1415) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1418 = "arith.andi"(%1416, %1417) : (i1, i1) -> (i1)
                        %1419 = "arith.divui"(%1271, %1242) : (i64, i64) -> (i64)
                        "scf.yield"(%1419) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1420 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1421 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1422 = "arith.minui"(%1241, %1421) : (i64, i64) -> (i64)
                %1423 = "arith.maxui"(%1422, %1420) : (i64, i64) -> (i64)
                %1424 = "arith.shrsi"(%1248, %1423) : (i64, i64) -> (i64)
                %1425 = "arith.subf"(%1247, %1249) : (f64, f64) -> (f64)
                %1426 = "arith.xori"(%1245, %1325) : (i64, i64) -> (i64)
                %1427 = "arith.constant"() {value=28 : i64} : () -> (i64)
                %1428 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1429 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1430 = "arith.cmpi"(%1251, %1428) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1431 = "scf.if"(%1430) ({
                    ^bb0(): 
                        %1432 = "arith.divui"(%1272, %1429) : (i64, i64) -> (i64)
                        "scf.yield"(%1432) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1433 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1434 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1435 = "arith.cmpi"(%1251, %1433) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1436 = "arith.cmpi"(%1272, %1434) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1437 = "arith.andi"(%1435, %1436) : (i1, i1) -> (i1)
                        %1438 = "arith.divui"(%1272, %1251) : (i64, i64) -> (i64)
                        "scf.yield"(%1438) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1439 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1440 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1441 = "arith.minui"(%1372, %1440) : (i64, i64) -> (i64)
                %1442 = "arith.maxui"(%1441, %1439) : (i64, i64) -> (i64)
                %1443 = "arith.shrsi"(%1256, %1442) : (i64, i64) -> (i64)
                %1444 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1445 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1446 = "arith.cmpi"(%1260, %1444) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1447 = "scf.if"(%1446) ({
                    ^bb0(): 
                        %1448 = "arith.remsi"(%1240, %1445) : (i64, i64) -> (i64)
                        "scf.yield"(%1448) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1449 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1450 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1451 = "arith.cmpi"(%1260, %1449) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1452 = "arith.cmpi"(%1240, %1450) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1453 = "arith.andi"(%1451, %1452) : (i1, i1) -> (i1)
                        %1454 = "scf.if"(%1453) ({
                            ^bb0(): 
                                %1455 = "arith.remsi"(%1240, %1445) : (i64, i64) -> (i64)
                                "scf.yield"(%1455) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1456 = "arith.remsi"(%1240, %1260) : (i64, i64) -> (i64)
                                "scf.yield"(%1456) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1454) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1457 = "arith.xori"(%1241, %1242) : (i64, i64) -> (i64)
                %1458 = "arith.maxui"(%1440, %1274) : (i64, i64) -> (i64)
                %1459 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1460 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1461 = "arith.cmpi"(%1284, %1459) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1462 = "scf.if"(%1461) ({
                    ^bb0(): 
                        %1463 = "arith.remsi"(%1446, %1460) : (i1, i1) -> (i1)
                        "scf.yield"(%1463) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1464 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1465 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1466 = "arith.cmpi"(%1284, %1464) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1467 = "arith.cmpi"(%1446, %1465) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1468 = "arith.andi"(%1466, %1467) : (i1, i1) -> (i1)
                        %1469 = "scf.if"(%1468) ({
                            ^bb0(): 
                                %1470 = "arith.remsi"(%1446, %1460) : (i1, i1) -> (i1)
                                "scf.yield"(%1470) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1471 = "arith.remsi"(%1446, %1284) : (i1, i1) -> (i1)
                                "scf.yield"(%1471) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1469) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1472 = "arith.maxsi"(%1372, %1439) : (i64, i64) -> (i64)
                %1473 = "arith.maxsi"(%1355, %1327) : (i64, i64) -> (i64)
                %1474 = "arith.subf"(%1403, %1401) : (f64, f64) -> (f64)
                %1475 = "arith.ori"(%1262, %1384) : (i1, i1) -> (i1)
                %1476 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1477 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1478 = "arith.minui"(%1323, %1477) : (i1, i1) -> (i1)
                %1479 = "arith.maxui"(%1478, %1476) : (i1, i1) -> (i1)
                %1480 = "arith.shli"(%1314, %1479) : (i1, i1) -> (i1)
                "arith.constant"() {value=0 : i64} : () -> (i64)
                %1481 = "arith.negf"(%1365) : (f64) -> (f64)
                %1482 = "arith.andi"(%1476, %1298) : (i1, i1) -> (i1)
                %1483 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1484 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1485 = "arith.cmpi"(%1444, %1483) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1486 = "scf.if"(%1485) ({
                    ^bb0(): 
                        %1487 = "arith.remsi"(%1370, %1484) : (i64, i64) -> (i64)
                        "scf.yield"(%1487) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1488 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1489 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1490 = "arith.cmpi"(%1444, %1488) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1491 = "arith.cmpi"(%1370, %1489) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1492 = "arith.andi"(%1490, %1491) : (i1, i1) -> (i1)
                        %1493 = "scf.if"(%1492) ({
                            ^bb0(): 
                                %1494 = "arith.remsi"(%1370, %1484) : (i64, i64) -> (i64)
                                "scf.yield"(%1494) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1495 = "arith.remsi"(%1370, %1444) : (i64, i64) -> (i64)
                                "scf.yield"(%1495) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1493) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1496 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1497 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1498 = "arith.minui"(%1483, %1497) : (i64, i64) -> (i64)
                %1499 = "arith.maxui"(%1498, %1496) : (i64, i64) -> (i64)
                %1500 = "arith.shli"(%1353, %1499) : (i64, i64) -> (i64)
                %1501, %1502 = "arith.addui_extended"(%1383, %1411) : (i1, i1) -> (i1, i1)
                %1503 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1504 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1505 = "arith.cmpi"(%1240, %1503) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1506 = "scf.if"(%1505) ({
                    ^bb0(): 
                        %1507 = "arith.floordivsi"(%1420, %1504) : (i64, i64) -> (i64)
                        "scf.yield"(%1507) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1508 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1509 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1510 = "arith.cmpi"(%1240, %1508) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1511 = "arith.cmpi"(%1420, %1509) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1512 = "arith.andi"(%1510, %1511) : (i1, i1) -> (i1)
                        %1513 = "scf.if"(%1512) ({
                            ^bb0(): 
                                %1514 = "arith.floordivsi"(%1420, %1504) : (i64, i64) -> (i64)
                                "scf.yield"(%1514) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1515 = "arith.floordivsi"(%1420, %1240) : (i64, i64) -> (i64)
                                "scf.yield"(%1515) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1513) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1516 = "arith.addi"(%1502, %1339) : (i1, i1) -> (i1)
                %1517 = "arith.addi"(%1313, %1383) : (i1, i1) -> (i1)
                %1518 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1519 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1520 = "arith.cmpi"(%1354, %1518) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1521 = "scf.if"(%1520) ({
                    ^bb0(): 
                        %1522 = "arith.remsi"(%1311, %1519) : (i1, i1) -> (i1)
                        "scf.yield"(%1522) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1523 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1524 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1525 = "arith.cmpi"(%1354, %1523) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1526 = "arith.cmpi"(%1311, %1524) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1527 = "arith.andi"(%1525, %1526) : (i1, i1) -> (i1)
                        %1528 = "scf.if"(%1527) ({
                            ^bb0(): 
                                %1529 = "arith.remsi"(%1311, %1519) : (i1, i1) -> (i1)
                                "scf.yield"(%1529) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1530 = "arith.remsi"(%1311, %1354) : (i1, i1) -> (i1)
                                "scf.yield"(%1530) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1528) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1531 = "arith.maxui"(%1476, %1284) : (i1, i1) -> (i1)
                %1532 = "arith.subi"(%1440, %1503) : (i64, i64) -> (i64)
                %1533 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1534 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1535 = "arith.minui"(%1516, %1534) : (i1, i1) -> (i1)
                %1536 = "arith.maxui"(%1535, %1533) : (i1, i1) -> (i1)
                %1537 = "arith.shrsi"(%1371, %1536) : (i1, i1) -> (i1)
                %1538 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1539 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1540 = "arith.cmpi"(%1472, %1538) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1541 = "scf.if"(%1540) ({
                    ^bb0(): 
                        %1542 = "arith.divui"(%1324, %1539) : (i64, i64) -> (i64)
                        "scf.yield"(%1542) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1543 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1544 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1545 = "arith.cmpi"(%1472, %1543) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1546 = "arith.cmpi"(%1324, %1544) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1547 = "arith.andi"(%1545, %1546) : (i1, i1) -> (i1)
                        %1548 = "arith.divui"(%1324, %1472) : (i64, i64) -> (i64)
                        "scf.yield"(%1548) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1549 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1550 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1551 = "arith.cmpi"(%1285, %1549) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1552 = "scf.if"(%1551) ({
                    ^bb0(): 
                        %1553 = "arith.ceildivui"(%1252, %1550) : (i64, i64) -> (i64)
                        "scf.yield"(%1553) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1554 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1555 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1556 = "arith.cmpi"(%1285, %1554) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1557 = "arith.cmpi"(%1252, %1555) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1558 = "arith.andi"(%1556, %1557) : (i1, i1) -> (i1)
                        %1559 = "arith.ceildivui"(%1252, %1285) : (i64, i64) -> (i64)
                        "scf.yield"(%1559) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1560 = "arith.minsi"(%1482, %1519) : (i1, i1) -> (i1)
                %1561 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1562 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1563 = "arith.cmpi"(%1443, %1561) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1564 = "scf.if"(%1563) ({
                    ^bb0(): 
                        %1565 = "arith.floordivsi"(%1370, %1562) : (i64, i64) -> (i64)
                        "scf.yield"(%1565) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1566 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1567 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1568 = "arith.cmpi"(%1443, %1566) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1569 = "arith.cmpi"(%1370, %1567) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1570 = "arith.andi"(%1568, %1569) : (i1, i1) -> (i1)
                        %1571 = "scf.if"(%1570) ({
                            ^bb0(): 
                                %1572 = "arith.floordivsi"(%1370, %1562) : (i64, i64) -> (i64)
                                "scf.yield"(%1572) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1573 = "arith.floordivsi"(%1370, %1443) : (i64, i64) -> (i64)
                                "scf.yield"(%1573) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1571) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1574 = "arith.addi"(%1272, %1338) : (i64, i64) -> (i64)
                %1575 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1576 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1577 = "arith.minui"(%1327, %1576) : (i64, i64) -> (i64)
                %1578 = "arith.maxui"(%1577, %1575) : (i64, i64) -> (i64)
                %1579 = "arith.shrui"(%1400, %1578) : (i64, i64) -> (i64)
                %1580 = "arith.minsi"(%1574, %1552) : (i64, i64) -> (i64)
                %1581 = "arith.maxui"(%1540, %1520) : (i1, i1) -> (i1)
                %1582, %1583 = "arith.mului_extended"(%1551, %1301) : (i1, i1) -> (i1, i1)
                "arith.constant"() {value=0 : i64} : () -> (i64)
                %1584 = "arith.addf"(%1246, %1247) : (f64, f64) -> (f64)
                %1585 = "arith.mulf"(%1403, %1474) : (f64, f64) -> (f64)
                %1586 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1587 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1588 = "arith.cmpi"(%1540, %1586) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1589 = "scf.if"(%1588) ({
                    ^bb0(): 
                        %1590 = "arith.remui"(%1583, %1587) : (i1, i1) -> (i1)
                        "scf.yield"(%1590) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1591 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1592 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1593 = "arith.cmpi"(%1540, %1591) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1594 = "arith.cmpi"(%1583, %1592) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1595 = "arith.andi"(%1593, %1594) : (i1, i1) -> (i1)
                        %1596 = "arith.remui"(%1583, %1540) : (i1, i1) -> (i1)
                        "scf.yield"(%1596) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1597 = "arith.constant"() {value=0.4 : f64} : () -> (f64)
                "arith.constant"() {value=0 : i64} : () -> (i64)
                %1598 = "arith.maxui"(%1260, %1288) : (i64, i64) -> (i64)
                %1599 = "arith.minui"(%1562, %1248) : (i64, i64) -> (i64)
                %1600, %1601 = "arith.addui_extended"(%1259, %1285) : (i64, i64) -> (i64, i1)
                %1602 = "arith.ori"(%1431, %1370) : (i64, i64) -> (i64)
                %1603 = "arith.constant"() {value=-15.0 : f64} : () -> (f64)
                %1604 = "arith.addi"(%1459, %1407) : (i1, i1) -> (i1)
                %1605 = "arith.subi"(%1383, %1385) : (i1, i1) -> (i1)
                %1606 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1607 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1608 = "arith.cmpi"(%1259, %1606) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1609 = "scf.if"(%1608) ({
                    ^bb0(): 
                        %1610 = "arith.remui"(%1541, %1607) : (i64, i64) -> (i64)
                        "scf.yield"(%1610) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1611 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1612 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1613 = "arith.cmpi"(%1259, %1611) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1614 = "arith.cmpi"(%1541, %1612) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1615 = "arith.andi"(%1613, %1614) : (i1, i1) -> (i1)
                        %1616 = "arith.remui"(%1541, %1259) : (i64, i64) -> (i64)
                        "scf.yield"(%1616) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1617 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1618 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1619 = "arith.cmpi"(%1443, %1617) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1620 = "scf.if"(%1619) ({
                    ^bb0(): 
                        %1621 = "arith.remsi"(%1442, %1618) : (i64, i64) -> (i64)
                        "scf.yield"(%1621) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1622 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1623 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1624 = "arith.cmpi"(%1443, %1622) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1625 = "arith.cmpi"(%1442, %1623) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1626 = "arith.andi"(%1624, %1625) : (i1, i1) -> (i1)
                        %1627 = "scf.if"(%1626) ({
                            ^bb0(): 
                                %1628 = "arith.remsi"(%1442, %1618) : (i64, i64) -> (i64)
                                "scf.yield"(%1628) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1629 = "arith.remsi"(%1442, %1443) : (i64, i64) -> (i64)
                                "scf.yield"(%1629) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1627) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1630 = "arith.minui"(%1496, %1503) : (i64, i64) -> (i64)
                "arith.constant"() {value=0 : i64} : () -> (i64)
                %1631 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1632 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1633 = "arith.cmpi"(%1598, %1631) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1634 = "scf.if"(%1633) ({
                    ^bb0(): 
                        %1635 = "arith.remui"(%1367, %1632) : (i64, i64) -> (i64)
                        "scf.yield"(%1635) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1636 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1637 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1638 = "arith.cmpi"(%1598, %1636) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1639 = "arith.cmpi"(%1367, %1637) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1640 = "arith.andi"(%1638, %1639) : (i1, i1) -> (i1)
                        %1641 = "arith.remui"(%1367, %1598) : (i64, i64) -> (i64)
                        "scf.yield"(%1641) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1642 = "arith.muli"(%1352, %1271) : (i64, i64) -> (i64)
                %1643 = "arith.ori"(%1606, %1340) : (i64, i64) -> (i64)
                %1644 = "arith.addf"(%1244, %1585) : (f64, f64) -> (f64)
                %1645 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1646 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1647 = "arith.cmpi"(%1499, %1645) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1648 = "scf.if"(%1647) ({
                    ^bb0(): 
                        %1649 = "arith.floordivsi"(%1457, %1646) : (i64, i64) -> (i64)
                        "scf.yield"(%1649) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1650 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1651 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1652 = "arith.cmpi"(%1499, %1650) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1653 = "arith.cmpi"(%1457, %1651) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1654 = "arith.andi"(%1652, %1653) : (i1, i1) -> (i1)
                        %1655 = "scf.if"(%1654) ({
                            ^bb0(): 
                                %1656 = "arith.floordivsi"(%1457, %1646) : (i64, i64) -> (i64)
                                "scf.yield"(%1656) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1657 = "arith.floordivsi"(%1457, %1499) : (i64, i64) -> (i64)
                                "scf.yield"(%1657) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1655) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1658 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1659 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1660 = "arith.cmpi"(%1341, %1658) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1661 = "scf.if"(%1660) ({
                    ^bb0(): 
                        %1662 = "arith.floordivsi"(%1599, %1659) : (i64, i64) -> (i64)
                        "scf.yield"(%1662) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1663 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1664 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1665 = "arith.cmpi"(%1341, %1663) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1666 = "arith.cmpi"(%1599, %1664) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1667 = "arith.andi"(%1665, %1666) : (i1, i1) -> (i1)
                        %1668 = "scf.if"(%1667) ({
                            ^bb0(): 
                                %1669 = "arith.floordivsi"(%1599, %1659) : (i64, i64) -> (i64)
                                "scf.yield"(%1669) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1670 = "arith.floordivsi"(%1599, %1341) : (i64, i64) -> (i64)
                                "scf.yield"(%1670) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1668) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1671 = "arith.muli"(%1632, %1431) : (i64, i64) -> (i64)
                %1672 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1673 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1674 = "arith.cmpi"(%1599, %1672) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1675 = "scf.if"(%1674) ({
                    ^bb0(): 
                        %1676 = "arith.remsi"(%1606, %1673) : (i64, i64) -> (i64)
                        "scf.yield"(%1676) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1677 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1678 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1679 = "arith.cmpi"(%1599, %1677) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1680 = "arith.cmpi"(%1606, %1678) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1681 = "arith.andi"(%1679, %1680) : (i1, i1) -> (i1)
                        %1682 = "scf.if"(%1681) ({
                            ^bb0(): 
                                %1683 = "arith.remsi"(%1606, %1673) : (i64, i64) -> (i64)
                                "scf.yield"(%1683) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1684 = "arith.remsi"(%1606, %1599) : (i64, i64) -> (i64)
                                "scf.yield"(%1684) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1682) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1685 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1686 = "arith.constant"() {value=63 : i64} : () -> (i64)
                %1687 = "arith.minui"(%1352, %1686) : (i64, i64) -> (i64)
                %1688 = "arith.maxui"(%1687, %1685) : (i64, i64) -> (i64)
                %1689 = "arith.shli"(%1648, %1688) : (i64, i64) -> (i64)
                %1690 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1691 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1692 = "arith.cmpi"(%1672, %1690) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1693 = "scf.if"(%1692) ({
                    ^bb0(): 
                        %1694 = "arith.divsi"(%1442, %1691) : (i64, i64) -> (i64)
                        "scf.yield"(%1694) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1695 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1696 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1697 = "arith.cmpi"(%1672, %1695) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1698 = "arith.cmpi"(%1442, %1696) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1699 = "arith.andi"(%1697, %1698) : (i1, i1) -> (i1)
                        %1700 = "scf.if"(%1699) ({
                            ^bb0(): 
                                %1701 = "arith.divsi"(%1442, %1691) : (i64, i64) -> (i64)
                                "scf.yield"(%1701) : (i64) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1702 = "arith.divsi"(%1442, %1672) : (i64, i64) -> (i64)
                                "scf.yield"(%1702) : (i64) -> ()
                            }) : (i1) -> (i64)
                        "scf.yield"(%1700) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1703 = "arith.muli"(%1477, %1531) : (i1, i1) -> (i1)
                %1704 = "arith.minsi"(%1372, %1288) : (i64, i64) -> (i64)
                %1705 = "arith.constant"() {value=0 : i64} : () -> (i64)
                %1706 = "arith.constant"() {value=1 : i64} : () -> (i64)
                %1707 = "arith.cmpi"(%1672, %1705) {predicate=0 : i64} : (i64, i64) -> (i1)
                %1708 = "scf.if"(%1707) ({
                    ^bb0(): 
                        %1709 = "arith.ceildivui"(%1352, %1706) : (i64, i64) -> (i64)
                        "scf.yield"(%1709) : (i64) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1710 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                        %1711 = "arith.constant"() {value=-9223372036854775808 : i64} : () -> (i64)
                        %1712 = "arith.cmpi"(%1672, %1710) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1713 = "arith.cmpi"(%1352, %1711) {predicate=0 : i64} : (i64, i64) -> (i1)
                        %1714 = "arith.andi"(%1712, %1713) : (i1, i1) -> (i1)
                        %1715 = "arith.ceildivui"(%1352, %1672) : (i64, i64) -> (i64)
                        "scf.yield"(%1715) : (i64) -> ()
                    }) : (i1) -> (i64)
                %1716, %1717 = "arith.addui_extended"(%1439, %1617) : (i64, i64) -> (i64, i1)
                %1718 = "arith.ori"(%1402, %1658) : (i64, i64) -> (i64)
                %1719 = "arith.ori"(%1259, %1260) : (i64, i64) -> (i64)
                %1720 = "arith.subf"(%1363, %1585) : (f64, f64) -> (f64)
                %1721 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %1722 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1723 = "arith.cmpi"(%1312, %1721) {predicate=0 : i64} : (i1, i1) -> (i1)
                %1724 = "scf.if"(%1723) ({
                    ^bb0(): 
                        %1725 = "arith.ceildivsi"(%1364, %1722) : (i1, i1) -> (i1)
                        "scf.yield"(%1725) : (i1) -> ()
                    }
                    ,{
                    ^bb0(): 
                        %1726 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1727 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                        %1728 = "arith.cmpi"(%1312, %1726) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1729 = "arith.cmpi"(%1364, %1727) {predicate=0 : i64} : (i1, i1) -> (i1)
                        %1730 = "arith.andi"(%1728, %1729) : (i1, i1) -> (i1)
                        %1731 = "scf.if"(%1730) ({
                            ^bb0(): 
                                %1732 = "arith.ceildivsi"(%1364, %1722) : (i1, i1) -> (i1)
                                "scf.yield"(%1732) : (i1) -> ()
                            }
                            ,{
                            ^bb0(): 
                                %1733 = "arith.ceildivsi"(%1364, %1312) : (i1, i1) -> (i1)
                                "scf.yield"(%1733) : (i1) -> ()
                            }) : (i1) -> (i1)
                        "scf.yield"(%1731) : (i1) -> ()
                    }) : (i1) -> (i1)
                %1734 = "arith.constant"() {value=-6 : i64} : () -> (i64)
                "func.return"(%1367, %1423) : (i64, i64) -> ()
            }) {sym_name="func1", function_type=(i64) -> (i64, i64)} : () -> ()
    }) : () -> ()
