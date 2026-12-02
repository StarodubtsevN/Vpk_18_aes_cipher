import sys
from systemrdl import RDLCompiler, RDLCompileError
from peakrdl_regblock import RegblockExporter
from peakrdl_regblock.cpuif.avalon import Avalon_Cpuif
from peakrdl_regblock.udps import ALL_UDPS

input_files = [
    "aes_regs.rdl"
]

# Create an instance of the compiler
rdlc = RDLCompiler()

# Register all UDPs that 'regblock' requires
for udp in ALL_UDPS:
    rdlc.register_udp(udp)

try:
    # Compile your RDL files
    for input_file in input_files:
        rdlc.compile_file(input_file)

    # Elaborate the design
    root = rdlc.elaborate()
except RDLCompileError:
    # A compilation error occurred. Exit with error code
    sys.exit(1)

# Export a SystemVerilog implementation
exporter = RegblockExporter()
exporter.export(
    root, "out_dir_regs",
    cpuif_cls=Avalon_Cpuif,
    retime_read_fanin=True,
    # retime_read_response=True,
    # retime_external_reg=True,
    # retime_external_regfile=True,
    # retime_external_mem=True,
    # retime_external_addrmap=True,
)