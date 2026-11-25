"""Schema-driven editor: round-trip save and domain facts."""

from __future__ import annotations

import pytest
from vmw.infra import domain_facts
from vmw.profiles import editor as pe
from vmw.profiles.loader import load_config

# -- round-trip save -------------------------------------------------------


def _seed_configs(tmp_path):
    src = load_config("example")  # ensure a valid document shape
    text = (
        "# a comment that must survive\n"
        "name: rtptest\n"
        "vm:\n  memory_mib: 4096\n  vcpus: 4\n"
        "device:\n  disk_bus: nvme\n  disk_size_gb: 100\n"
    )
    (tmp_path / "rtptest.yml").write_text(text)
    return src


def test_roundtrip_preserves_comments(tmp_path):
    _seed_configs(tmp_path)
    doc = pe.load_roundtrip("rtptest", configs_dir=tmp_path)
    doc["device"]["disk_bus"] = "sata"
    pe.save("rtptest", doc, configs_dir=tmp_path)
    saved = (tmp_path / "rtptest.yml").read_text()
    assert "# a comment that must survive" in saved
    assert "disk_bus: sata" in saved


def test_save_rejects_invalid_profile(tmp_path):
    _seed_configs(tmp_path)
    doc = pe.load_roundtrip("rtptest", configs_dir=tmp_path)
    doc["vm"]["vcpus"] = 0  # ge=1
    with pytest.raises(Exception):  # noqa: B017 - pydantic ValidationError
        pe.save("rtptest", doc, configs_dir=tmp_path)
    # the file on disk is untouched
    assert "vcpus: 4" in (tmp_path / "rtptest.yml").read_text()


def test_unmodified_save_is_byte_identical(tmp_path):
    _seed_configs(tmp_path)
    before = (tmp_path / "rtptest.yml").read_text()
    doc = pe.load_roundtrip("rtptest", configs_dir=tmp_path)
    pe.save("rtptest", doc, configs_dir=tmp_path)
    after = (tmp_path / "rtptest.yml").read_text()
    assert before == after


# -- domain facts ----------------------------------------------------------


def test_domain_facts_from_profile_shows_intended_bus():
    profile = load_config("example")
    facts = domain_facts.facts_from_profile(profile)
    assert facts.defined is False
    assert facts.disk_bus == "nvme"  # the profile's intent
    assert "not deployed" in facts.source_label


def test_parse_dumpxml_reads_sata_drift():
    xml = """
    <domain>
      <devices>
        <disk type='file' device='disk'>
          <target dev='sda' bus='sata'/>
        </disk>
        <interface type='network'>
          <mac address='52:54:00:e1:1a:96'/>
          <source network='vmw-Router'/>
        </interface>
        <hostdev mode='subsystem' type='pci'/>
        <tpm model='tpm-crb'><backend type='emulator' version='2.0'/></tpm>
      </devices>
      <os><loader>/opt/vmw/firmware/OVMF_CODE.fd</loader></os>
    </domain>
    """
    facts = domain_facts.parse_dumpxml("aptwannabe", xml)
    assert facts.defined is True
    assert facts.disk_bus == "sata"  # the live drift, visible at a glance
    assert facts.mac == "52:54:00:e1:1a:96"
    assert facts.gpu == "pci passthrough"
