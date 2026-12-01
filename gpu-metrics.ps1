param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('adapters', 'usage')]
  [string]$Mode
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

if ($Mode -eq 'adapters') {
  $dxgiSource = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
public struct DxgiAdapterDescription
{
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string Description;
    public uint VendorId;
    public uint DeviceId;
    public uint SubSysId;
    public uint Revision;
    public UIntPtr DedicatedVideoMemory;
    public UIntPtr DedicatedSystemMemory;
    public UIntPtr SharedSystemMemory;
    public long AdapterLuid;
    public uint Flags;
}

[ComImport, Guid("770aae78-f26f-4dba-a829-253c83d1b387"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IDxgiFactory
{
    [PreserveSig] int SetPrivateData(ref Guid name, uint size, IntPtr data);
    [PreserveSig] int SetPrivateDataInterface(ref Guid name, IntPtr data);
    [PreserveSig] int GetPrivateData(ref Guid name, ref uint size, IntPtr data);
    [PreserveSig] int GetParent(ref Guid iid, out IntPtr parent);
    [PreserveSig] int EnumAdapters(uint index, out IntPtr adapter);
    [PreserveSig] int MakeWindowAssociation(IntPtr window, uint flags);
    [PreserveSig] int GetWindowAssociation(out IntPtr window);
    [PreserveSig] int CreateSwapChain(IntPtr device, IntPtr desc, out IntPtr swapChain);
    [PreserveSig] int CreateSoftwareAdapter(IntPtr module, out IntPtr adapter);
    [PreserveSig] int EnumAdapters1(uint index, out IDxgiAdapter adapter);
    [PreserveSig] bool IsCurrent();
}

[ComImport, Guid("29038f61-3839-4626-91fd-086879011a05"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IDxgiAdapter
{
    [PreserveSig] int SetPrivateData(ref Guid name, uint size, IntPtr data);
    [PreserveSig] int SetPrivateDataInterface(ref Guid name, IntPtr data);
    [PreserveSig] int GetPrivateData(ref Guid name, ref uint size, IntPtr data);
    [PreserveSig] int GetParent(ref Guid iid, out IntPtr parent);
    [PreserveSig] int EnumOutputs(uint index, out IntPtr output);
    [PreserveSig] int GetDescription(out IntPtr description);
    [PreserveSig] int CheckInterfaceSupport(ref Guid iid, out long driverVersion);
    [PreserveSig] int GetDescription1(out DxgiAdapterDescription description);
}

public static class DxgiAdapterLookup
{
    [DllImport("dxgi.dll", EntryPoint = "CreateDXGIFactory1", PreserveSig = true)]
    private static extern int CreateFactory(ref Guid iid, out IDxgiFactory factory);

    public static string[] Enumerate()
    {
        IDxgiFactory factory;
        Guid iid = typeof(IDxgiFactory).GUID;
        Marshal.ThrowExceptionForHR(CreateFactory(ref iid, out factory));
        List<string> adapters = new List<string>();

        for (uint index = 0; ; index++)
        {
            IDxgiAdapter adapter;
            int result = factory.EnumAdapters1(index, out adapter);
            if (result == unchecked((int)0x887A0002)) break;
            Marshal.ThrowExceptionForHR(result);

            DxgiAdapterDescription description;
            Marshal.ThrowExceptionForHR(adapter.GetDescription1(out description));
            ulong luid = unchecked((ulong)description.AdapterLuid);
            adapters.Add(String.Format(
                System.Globalization.CultureInfo.InvariantCulture,
                "luid_0x{0:x8}_0x{1:x8}|{2}|{3}|{4}|{5}",
                (uint)(luid >> 32),
                (uint)luid,
                description.VendorId,
                description.DedicatedVideoMemory.ToUInt64(),
                description.Flags,
                description.Description.Replace("|", " ")));
            Marshal.ReleaseComObject(adapter);
        }

        Marshal.ReleaseComObject(factory);
        return adapters.ToArray();
    }
}
'@

  Add-Type -TypeDefinition $dxgiSource -Language CSharp
  $adapters = foreach ($adapter in [DxgiAdapterLookup]::Enumerate()) {
    $parts = $adapter -split '\|', 5
    [pscustomobject]@{
      luid = $parts[0].ToLowerInvariant()
      vendorId = [int]$parts[1]
      dedicatedVideoMemory = [double]$parts[2]
      flags = [int]$parts[3]
      name = $parts[4]
    }
  }
  ConvertTo-Json -InputObject @($adapters) -Compress
  exit 0
}

$engineLoads = foreach (
  $engine in Get-CimInstance -ClassName Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine
) {
  if (
    $engine.Name -match
    '^pid_\d+_(luid_0x[0-9a-f]+_0x[0-9a-f]+_phys_\d+_eng_\d+_engtype_.+)$'
  ) {
    [pscustomobject]@{
      engineKey = $Matches[1].ToLowerInvariant()
      utilization = [double]$engine.UtilizationPercentage
    }
  }
}

$perEngine = foreach ($engine in ($engineLoads | Group-Object engineKey)) {
  $luid = [regex]::Match(
    $engine.Name,
    '^(luid_0x[0-9a-f]+_0x[0-9a-f]+)_',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
  ).Groups[1].Value.ToLowerInvariant()
  $utilization = ($engine.Group | Measure-Object utilization -Sum).Sum

  [pscustomobject]@{
    luid = $luid
    utilization = [math]::Min(100, $utilization)
  }
}

$adapters = foreach ($adapter in ($perEngine | Group-Object luid)) {
  [pscustomobject]@{
    luid = $adapter.Name
    utilization = [math]::Round(
      ($adapter.Group | Measure-Object utilization -Maximum).Maximum
    )
  }
}

ConvertTo-Json -InputObject @($adapters) -Compress
